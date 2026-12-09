import 'dart:convert';
import '../core/api_client.dart';
import '../core/api_exception.dart';
import 'models.dart';
import 'stores.dart';

class ValidInRepository {
  ValidInRepository({
    required this.api,
    required this.store,
    required this.tokens,
  });

  final ApiClient api;
  final KeyValueStore store;
  final TokenStore tokens;

  static const _kUser = 'validin_user_v4';
  static const _kDocsCache = 'validin_cache_docs_v4';
  static const _kLogsCache = 'validin_cache_logs_v4';
  static const _kPendingQueue = 'validin_pending_queue_v4';

  // ── Session & Authentication ───────────────────────────────────────────────

  Future<UserProfile> login(String identifier, String password) async {
    final json = await api.post(
      '/auth/login',
      {
        'identifier': identifier.trim(),
        'password': password,
      },
      protected: false,
      suppressUnauthorizedHook: true,
    );
    final data = Map<String, dynamic>.from(json['data'] as Map);
    final token = data['token']?.toString() ?? '';
    api.token = token;
    await tokens.saveToken(token);

    final user = UserProfile.fromApiJson(
      Map<String, dynamic>.from(data['user'] as Map),
    );
    await store.write(_kUser, jsonEncode(user.toJson()));
    return user;
  }

  Future<List<UserProfile>> fetchAdminUsers() async {
    final json = await api.get('/admin/users', protected: true);
    final list = (json['data'] as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => UserProfile.fromApiJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<UserProfile> adminCreateUser({
    required String name,
    required String idNum,
    required String password,
    String role = 'sekretaris',
    String email = '',
    String title = '',
  }) async {
    final json = await api.post(
      '/admin/users',
      {
        'name': name.trim(),
        'idNum': idNum.trim(),
        'password': password,
        'role': role,
        if (email.trim().isNotEmpty) 'email': email.trim(),
        if (title.trim().isNotEmpty) 'title': title.trim(),
      },
      protected: true,
    );
    final data = Map<String, dynamic>.from(json['data'] as Map);
    return UserProfile.fromApiJson(
      Map<String, dynamic>.from(data['user'] as Map),
    );
  }

  Future<UserProfile?> restoreSession() async {
    final savedToken = await tokens.readToken();
    final savedUser = await store.read(_kUser);
    if (savedToken == null ||
        savedToken.isEmpty ||
        savedUser == null ||
        savedUser.isEmpty) {
      return null;
    }
    try {
      api.token = savedToken;
      final decoded = Map<String, dynamic>.from(jsonDecode(savedUser) as Map);
      return UserProfile.fromApiJson(decoded);
    } catch (_) {
      await clearLocalSession(preserveQueue: true);
      return null;
    }
  }

  Future<void> logout({bool revokeRemote = true, bool clearQueue = false}) async {
    if (revokeRemote && api.token != null && api.token!.isNotEmpty) {
      try {
        await api.post(
          '/auth/logout',
          const {},
          protected: true,
          suppressUnauthorizedHook: true,
        );
      } catch (_) {}
    }
    await clearLocalSession(preserveQueue: !clearQueue);
  }

  Future<void> clearLocalSession({bool preserveQueue = true}) async {
    api.token = null;
    await tokens.clearToken();
    await store.remove(_kUser);
    await store.remove(_kDocsCache);
    await store.remove(_kLogsCache);
    if (!preserveQueue) {
      await store.remove(_kPendingQueue);
    }
  }

  // ── Cached Read Operations (Server First, Cache on NetworkException) ───────

  Future<Fetched<T>> _cached<T>({
    required String key,
    required Future<Map<String, dynamic>> Function() fetch,
    required T Function(dynamic data) parse,
  }) async {
    try {
      final json = await fetch();
      final now = DateTime.now();
      await store.write(
        key,
        jsonEncode({
          'saved_at': now.toIso8601String(),
          'data': json['data'],
        }),
      );
      return Fetched(parse(json['data']), fromCache: false, savedAt: now);
    } on NetworkException {
      final raw = await store.read(key);
      if (raw == null || raw.isEmpty) rethrow;
      final cachedMap = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final savedAt =
          DateTime.tryParse(cachedMap['saved_at']?.toString() ?? '');
      return Fetched(
        parse(cachedMap['data']),
        fromCache: true,
        savedAt: savedAt,
      );
    }
  }

  Future<Fetched<List<LetterDocument>>> documents({
    String? status,
    String? type,
  }) {
    final query = <String, String>{};
    if (status != null && status.isNotEmpty && status != 'all') {
      query['status'] = status;
    }
    if (type != null && type.isNotEmpty && type != 'all') {
      query['type'] = type;
    }
    return _cached<List<LetterDocument>>(
      key: _kDocsCache,
      fetch: () => api.get(
        '/documents',
        query: query.isEmpty ? null : query,
      ),
      parse: (raw) => (raw as List)
          .map((e) => LetterDocument.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<Fetched<List<SecurityScanLog>>> securityLogs() {
    return _cached<List<SecurityScanLog>>(
      key: _kLogsCache,
      fetch: () => api.get('/security-logs'),
      parse: (raw) => (raw as List)
          .map((e) => SecurityScanLog.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<List<RoomAvailabilitySlot>> checkAvailability({
    required String location,
    String? eventDate,
  }) async {
    final query = <String, String>{
      'location': location.trim(),
      if (eventDate != null && eventDate.trim().isNotEmpty)
        'eventDate': eventDate.trim(),
    };
    final json = await api.get('/documents/availability', query: query);
    final list = (json['data'] as List? ?? const []);
    return list
        .map((e) =>
            RoomAvailabilitySlot.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  // ── Offline Queue & Idempotent Submission (client_ref) ─────────────────────

  Future<List<SubmissionDraft>> pending() async {
    final raw = await store.read(_kPendingQueue);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => SubmissionDraft.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveQueue(List<SubmissionDraft> drafts) async {
    if (drafts.isEmpty) {
      await store.remove(_kPendingQueue);
      return;
    }
    await store.write(
      _kPendingQueue,
      jsonEncode(drafts.map((d) => d.toJson()).toList()),
    );
  }

  Future<SubmissionResult> _sendDraft(SubmissionDraft draft) async {
    final json = await api.post('/documents', draft.toApi(), protected: true);
    final httpStatus = json['_httpStatus'] as int? ?? 201;
    final already = json['alreadyRecorded'] == true || httpStatus == 200;
    final doc = LetterDocument.fromJson(
      Map<String, dynamic>.from(json['data'] as Map),
    ).copyWith(
      attachmentName: draft.attachmentName,
      attachmentSizeBytes: draft.attachmentSizeBytes,
    );
    await _upsertDocInCache(doc);
    return SubmissionResult(
      outcome: already ? SubmitOutcome.alreadyRecorded : SubmitOutcome.created,
      document: doc,
    );
  }

  Future<SubmissionResult> submitDocument(SubmissionDraft draft) async {
    draft.lastError = null;
    try {
      final result = await _sendDraft(draft);
      final currentQueue = await pending();
      if (currentQueue.any((q) => q.clientRef == draft.clientRef)) {
        await _saveQueue(
          currentQueue.where((q) => q.clientRef != draft.clientRef).toList(),
        );
      }
      return result;
    } on NetworkException {
      final currentQueue = await pending();
      final idx =
          currentQueue.indexWhere((q) => q.clientRef == draft.clientRef);
      if (idx != -1) {
        currentQueue[idx] = draft;
      } else {
        currentQueue.add(draft);
      }
      await _saveQueue(currentQueue);
      return SubmissionResult(
        outcome: SubmitOutcome.queued,
        document: draft.toPreviewDocument(),
      );
    }
  }

  Future<SyncReport> syncPending() async {
    final queue = await pending();
    final report = SyncReport();
    if (queue.isEmpty) return report;

    final sisa = <SubmissionDraft>[];
    for (var i = 0; i < queue.length; i++) {
      final d = queue[i];
      if (d.lastError != null && d.lastError!.isNotEmpty) {
        sisa.add(d);
        report.failed++;
        continue;
      }
      try {
        await _sendDraft(d);
        report.sent++;
      } on NetworkException {
        report.offline = true;
        sisa.addAll(queue.sublist(i));
        break;
      } on ValidationException catch (e) {
        d.lastError = e.firstFieldError ?? e.message;
        sisa.add(d);
        report.failed++;
      } on ForbiddenException catch (e) {
        d.lastError = e.message;
        sisa.add(d);
        report.failed++;
      }
      // Note: UnauthorizedException (401) intentionally bubbles up without
      // overwriting the queue, keeping pending items intact until re-login.
    }

    await _saveQueue(sisa);
    report.remaining = sisa.length;
    return report;
  }

  Future<void> discardPending(String clientRef) async {
    final queue = await pending();
    await _saveQueue(queue.where((d) => d.clientRef != clientRef).toList());
  }

  Future<SubmissionDraft?> takePendingForEdit(String clientRef) async {
    final queue = await pending();
    final idx = queue.indexWhere((d) => d.clientRef == clientRef);
    if (idx == -1) return null;
    final found = queue[idx];
    await _saveQueue(queue.where((d) => d.clientRef != clientRef).toList());
    found.lastError = null;
    return found;
  }

  // ── Document Workflow Actions ──────────────────────────────────────────────

  Future<LetterDocument> approveDocument(
    String id,
    String role, {
    String? dispositionNote,
  }) async {
    final json = await api.post(
      '/documents/$id/approve',
      {
        'role': role,
        if (dispositionNote != null) 'dispositionNote': dispositionNote,
      },
      protected: true,
    );
    final updated = LetterDocument.fromJson(
      Map<String, dynamic>.from(json['data'] as Map),
    );
    await _upsertDocInCache(updated);
    return updated;
  }

  Future<LetterDocument> rejectDocument(
    String id,
    String role,
    String reason,
  ) async {
    final json = await api.post(
      '/documents/$id/reject',
      {
        'role': role,
        'reason': reason,
      },
      protected: true,
    );
    final updated = LetterDocument.fromJson(
      Map<String, dynamic>.from(json['data'] as Map),
    );
    await _upsertDocInCache(updated);
    return updated;
  }

  Future<LetterDocument> updateDocument(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final json = await api.put('/documents/$id', payload, protected: true);
    final updated = LetterDocument.fromJson(
      Map<String, dynamic>.from(json['data'] as Map),
    );
    await _upsertDocInCache(updated);
    return updated;
  }

  Future<void> deleteDocument(String id) async {
    await api.delete('/documents/$id', protected: true);
    await _removeDocFromCache(id);
  }

  // ── QR Verification & Security Logbook ─────────────────────────────────────

  Future<LetterDocument?> verifyQrToken(String rawInput) async {
    String clean = rawInput.trim();
    if (clean.contains('token=')) {
      clean = clean.split('token=').last.split('&').first;
    }
    if (clean.isEmpty) return null;

    try {
      final encoded = Uri.encodeComponent(clean);
      final json = await api.get('/verification/$encoded');
      final d = Map<String, dynamic>.from(json['data'] as Map);
      return LetterDocument(
        id: d['id']?.toString() ?? '',
        regNumber: d['regNumber']?.toString() ?? '',
        title: d['title']?.toString() ?? '',
        type: 'Dokumen Resmi FT UNTIDAR',
        eventName: d['title']?.toString() ?? '',
        location: d['location']?.toString() ?? '',
        eventDate: d['eventDate']?.toString() ?? '',
        eventTime: d['eventTime']?.toString() ?? '',
        submitterName: d['submitterName']?.toString() ?? '',
        contactPerson: d['contactPerson']?.toString() ?? '',
        status: 'disetujui',
        qrToken: d['token']?.toString() ?? clean,
        dispositionNote: d['dispositionNote']?.toString() ?? '',
      );
    } on NotFoundException {
      return null;
    } on NetworkException {
      final cached = await _readCachedDocsOnly();
      final lower = clean.toLowerCase();
      for (final doc in cached) {
        if (!doc.isApproved) continue;
        if (doc.qrToken.toLowerCase() == lower ||
            doc.regNumber.toLowerCase() == lower ||
            doc.id.toLowerCase() == lower) {
          return doc;
        }
      }
      rethrow;
    }
  }

  Future<SecurityScanLog> recordSecurityLog(SecurityScanLog log) async {
    final json = await api.post(
      '/security-logs',
      log.toJson(),
      protected: true,
    );
    final saved = SecurityScanLog.fromJson(
      Map<String, dynamic>.from(json['data'] as Map),
    );
    await _prependSecurityLogInCache(saved);
    return saved;
  }

  // ── Internal Cache Helpers ─────────────────────────────────────────────────

  Future<List<LetterDocument>> _readCachedDocsOnly() async {
    final raw = await store.read(_kDocsCache);
    if (raw == null || raw.isEmpty) return [];
    try {
      final c = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final list = c['data'] as List? ?? const [];
      return list
          .map((e) => LetterDocument.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _upsertDocInCache(LetterDocument doc) async {
    final docs = await _readCachedDocsOnly();
    final idx = docs.indexWhere((d) => d.id == doc.id);
    if (idx != -1) {
      docs[idx] = doc;
    } else {
      docs.insert(0, doc);
    }
    await store.write(
      _kDocsCache,
      jsonEncode({
        'saved_at': DateTime.now().toIso8601String(),
        'data': docs.map((d) => d.toJson()).toList(),
      }),
    );
  }

  Future<void> _removeDocFromCache(String id) async {
    final docs = await _readCachedDocsOnly();
    final filtered = docs.where((d) => d.id != id).toList();
    await store.write(
      _kDocsCache,
      jsonEncode({
        'saved_at': DateTime.now().toIso8601String(),
        'data': filtered.map((d) => d.toJson()).toList(),
      }),
    );
  }

  Future<void> _prependSecurityLogInCache(SecurityScanLog log) async {
    final raw = await store.read(_kLogsCache);
    final logs = <SecurityScanLog>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final c = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        final list = c['data'] as List? ?? const [];
        logs.addAll(
          list.map((e) =>
              SecurityScanLog.fromJson(Map<String, dynamic>.from(e as Map))),
        );
      } catch (_) {}
    }
    logs.insert(0, log);
    await store.write(
      _kLogsCache,
      jsonEncode({
        'saved_at': DateTime.now().toIso8601String(),
        'data': logs.map((l) => l.toJson()).toList(),
      }),
    );
  }
}
