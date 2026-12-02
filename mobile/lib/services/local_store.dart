import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/letter_document.dart';
import 'api_service.dart';

class StoreActionResult<T> {
  final T? data;
  final String? errorMessage;
  final bool savedLocallyOnly;

  const StoreActionResult({
    this.data,
    this.errorMessage,
    this.savedLocallyOnly = false,
  });

  bool get isOk => errorMessage == null;
}

/// Persistent local store backed by SharedPreferences with authenticated API sync.
class LocalStore extends ChangeNotifier {
  static final LocalStore _instance = LocalStore._internal();
  factory LocalStore() => _instance;
  LocalStore._internal();

  static const _docsPrefsKey = 'validin_mobile_docs_v2';
  static const _logsPrefsKey = 'validin_mobile_logs_v2';
  static const _tokenPrefsKey = 'validin_mobile_token_v2';
  static const _userPrefsKey = 'validin_mobile_user_v2';

  final ApiService _apiService = ApiService();
  ApiService get apiService => _apiService;

  bool _isApiConnected = false;
  bool get isApiConnected => _isApiConnected;
  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;
  bool _initialized = false;
  bool get isInitialized => _initialized;

  String? _authToken;
  UserProfile? _authUser;
  bool _guestMode = false;
  String? _selectedPassDocId;

  bool get isAuthenticated =>
      _authToken != null && _authToken!.isNotEmpty && _authUser != null;
  bool get isGuestMode => _guestMode && !isAuthenticated;
  bool get canEnterShell => isAuthenticated || _guestMode;
  UserProfile? get currentUser => _authUser;
  String get currentRole => _authUser?.role ?? (_guestMode ? 'publik' : '');
  String? get selectedPassDocId => _selectedPassDocId;

  final List<LetterDocument> _docs = [];
  final List<SecurityScanLog> _securityLogs = [];

  // ── Initialization & Persistence ─────────────────────────────────────────
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _loadFromPrefs();
    await syncWithApi();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_tokenPrefsKey);
      final rawUser = prefs.getString(_userPrefsKey);
      if (savedToken != null &&
          savedToken.isNotEmpty &&
          rawUser != null &&
          rawUser.isNotEmpty) {
        final userMap = Map<String, dynamic>.from(jsonDecode(rawUser));
        _authToken = savedToken;
        _authUser = UserProfile.fromApiJson(userMap);
        _apiService.setAuthToken(savedToken);
      }

      final rawDocs = prefs.getString(_docsPrefsKey);
      if (rawDocs != null && rawDocs.isNotEmpty) {
        final decoded = jsonDecode(rawDocs) as List;
        _docs
          ..clear()
          ..addAll(decoded
              .map((e) => LetterDocument.fromJson(Map<String, dynamic>.from(e))));
      }

      final rawLogs = prefs.getString(_logsPrefsKey);
      if (rawLogs != null && rawLogs.isNotEmpty) {
        final decoded = jsonDecode(rawLogs) as List;
        _securityLogs
          ..clear()
          ..addAll(decoded.map(
              (e) => SecurityScanLog.fromJson(Map<String, dynamic>.from(e))));
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_authToken != null && _authUser != null) {
        await prefs.setString(_tokenPrefsKey, _authToken!);
        await prefs.setString(_userPrefsKey, jsonEncode(_authUser!.toJson()));
      } else {
        await prefs.remove(_tokenPrefsKey);
        await prefs.remove(_userPrefsKey);
      }
      await prefs.setString(
          _docsPrefsKey, jsonEncode(_docs.map((d) => d.toJson()).toList()));
      await prefs.setString(_logsPrefsKey,
          jsonEncode(_securityLogs.map((l) => l.toJson()).toList()));
    } catch (_) {}
  }

  // ── Authentication ────────────────────────────────────────────────────────
  Future<String?> login({
    required String identifier,
    required String password,
  }) async {
    final res = await _apiService.login(
      identifier: identifier,
      password: password,
    );
    if (!res.isSuccess || res.data == null) {
      return res.errorMessage ?? 'Gagal masuk ke akun.';
    }
    await _applyAuthSession(res.data!);
    await syncWithApi();
    return null;
  }

  Future<String?> registerStudent({
    required String name,
    required String npm,
    required String password,
    String role = 'sekretaris',
  }) async {
    final res = await _apiService.registerStudent(
      name: name,
      npm: npm,
      password: password,
      role: role,
    );
    if (!res.isSuccess || res.data == null) {
      return res.errorMessage ?? 'Pendaftaran akun gagal.';
    }
    await _applyAuthSession(res.data!);
    await syncWithApi();
    return null;
  }

  Future<void> _applyAuthSession(AuthSessionResult session) async {
    _authToken = session.token;
    _authUser = UserProfile.fromApiJson(session.user);
    _guestMode = false;
    _isApiConnected = true;
    _apiService.setAuthToken(session.token);
    await _saveToPrefs();
    notifyListeners();
  }

  void enterGuestVerifyMode() {
    _guestMode = true;
    notifyListeners();
    syncWithApi();
  }

  Future<void> logout() async {
    _authToken = null;
    _authUser = null;
    _guestMode = false;
    _selectedPassDocId = null;
    _apiService.setAuthToken(null);
    await _saveToPrefs();
    notifyListeners();
  }

  void selectPassDoc(String? docId) {
    _selectedPassDocId = docId;
    notifyListeners();
  }

  UserProfile getProfile(String role) {
    if (_authUser != null && _authUser!.role == role) {
      return _authUser!;
    }
    if (role == 'publik' || _guestMode) {
      return UserProfile(
        role: 'publik',
        name: 'Tamu Verifikasi Publik',
        idNum: 'Akses Cek QR',
        roleLabel: 'Verifikasi QR',
        dept: 'Fakultas Teknik UNTIDAR',
        dutyDesc: 'Memindai dan memeriksa keabsahan QR surat resmi.',
      );
    }
    return UserProfile(
      role: 'sekretaris',
      name: 'Belum Masuk',
      idNum: '-',
      roleLabel: 'Tamu',
      dept: 'Fakultas Teknik UNTIDAR',
      dutyDesc: 'Masuk dengan akun terdaftar untuk mengelola surat.',
    );
  }

  // ── Docs (Remote Sync + Offline Cache) ────────────────────────────────────
  List<LetterDocument> getDocs() => List.unmodifiable(_docs);

  LetterDocument? getDocById(String id) {
    try {
      return _docs.firstWhere((d) => d.id == id);
    } catch (_) {
      return null;
    }
  }

  void _upsertLocal(LetterDocument doc) {
    final idx = _docs.indexWhere((d) => d.id == doc.id);
    if (idx != -1) {
      _docs[idx] = doc;
    } else {
      _docs.insert(0, doc);
    }
    _saveToPrefs();
    notifyListeners();
  }

  void _removeLocal(String id) {
    _docs.removeWhere((d) => d.id == id);
    if (_selectedPassDocId == id) _selectedPassDocId = null;
    _saveToPrefs();
    notifyListeners();
  }

  Future<bool> syncWithApi() async {
    _isSyncing = true;
    notifyListeners();
    try {
      final remoteDocs = await _apiService.fetchDocuments();
      if (remoteDocs != null) {
        _docs
          ..clear()
          ..addAll(remoteDocs);
        _isApiConnected = true;

        final remoteLogs = await _apiService.fetchSecurityLogs();
        if (remoteLogs != null) {
          _securityLogs
            ..clear()
            ..addAll(remoteLogs.map(SecurityScanLog.fromJson));
        }

        await _saveToPrefs();
        _isSyncing = false;
        notifyListeners();
        return true;
      }
    } catch (_) {}
    _isApiConnected = false;
    _isSyncing = false;
    notifyListeners();
    return false;
  }

  Future<StoreActionResult<LetterDocument>> submitDoc(
      LetterDocument localDoc, Map<String, dynamic> payload) async {
    final res = await _apiService.submitDocument(payload);
    if (res.unauthorized) {
      await logout();
      return StoreActionResult(errorMessage: res.errorMessage);
    }
    if (res.data != null) {
      _isApiConnected = true;
      final saved = res.data!.copyWith(
        attachmentName: localDoc.attachmentName,
        attachmentSizeBytes:
            res.data!.attachmentSizeBytes ?? localDoc.attachmentSizeBytes,
      );
      _upsertLocal(saved);
      return StoreActionResult(data: saved);
    }
    if (res.errorMessage != null &&
        !res.errorMessage!.contains('Tidak dapat terhubung ke server')) {
      return StoreActionResult(errorMessage: res.errorMessage);
    }
    return StoreActionResult(
      errorMessage:
          res.errorMessage ?? 'Server tidak terjangkau. Periksa koneksi internet Anda.',
    );
  }

  Future<StoreActionResult<LetterDocument>> approveDoc(
    LetterDocument localUpdated,
    String role, {
    String? dispositionNote,
  }) async {
    final res = await _apiService.approveDocument(
      localUpdated.id,
      role,
      dispositionNote: dispositionNote,
    );
    if (res.unauthorized) {
      await logout();
      return StoreActionResult(errorMessage: res.errorMessage);
    }
    if (res.data != null) {
      _isApiConnected = true;
      final merged = res.data!.copyWith(
        attachmentName: res.data!.attachmentName.isNotEmpty
            ? res.data!.attachmentName
            : localUpdated.attachmentName,
        attachmentSizeBytes:
            res.data!.attachmentSizeBytes ?? localUpdated.attachmentSizeBytes,
      );
      _upsertLocal(merged);
      return StoreActionResult(data: merged);
    }
    return StoreActionResult(
      errorMessage: res.errorMessage ?? 'Gagal menyetujui surat di server.',
    );
  }

  Future<StoreActionResult<LetterDocument>> rejectDoc(
    LetterDocument localUpdated,
    String role,
    String reason,
  ) async {
    final res = await _apiService.rejectDocument(localUpdated.id, role, reason);
    if (res.unauthorized) {
      await logout();
      return StoreActionResult(errorMessage: res.errorMessage);
    }
    if (res.data != null) {
      _isApiConnected = true;
      _upsertLocal(res.data!);
      return StoreActionResult(data: res.data!);
    }
    return StoreActionResult(
      errorMessage: res.errorMessage ?? 'Gagal mengembalikan surat untuk revisi.',
    );
  }

  Future<StoreActionResult<LetterDocument>> editDoc(
      LetterDocument localUpdated, Map<String, dynamic> payload) async {
    final res = await _apiService.updateDocument(localUpdated.id, payload);
    if (res.unauthorized) {
      await logout();
      return StoreActionResult(errorMessage: res.errorMessage);
    }
    if (res.data != null) {
      _isApiConnected = true;
      final merged = res.data!.copyWith(
        attachmentName: res.data!.attachmentName.isNotEmpty
            ? res.data!.attachmentName
            : localUpdated.attachmentName,
        attachmentSizeBytes:
            res.data!.attachmentSizeBytes ?? localUpdated.attachmentSizeBytes,
      );
      _upsertLocal(merged);
      return StoreActionResult(data: merged);
    }
    return StoreActionResult(
      errorMessage: res.errorMessage ?? 'Gagal menyimpan revisi ke server.',
    );
  }

  Future<StoreActionResult<bool>> deleteDocRemoteOrLocal(String id) async {
    final res = await _apiService.deleteDocument(id);
    if (res.unauthorized) {
      await logout();
      return StoreActionResult(errorMessage: res.errorMessage);
    }
    if (res.data == true) {
      _isApiConnected = true;
      _removeLocal(id);
      return const StoreActionResult(data: true);
    }
    return StoreActionResult(
      errorMessage: res.errorMessage ?? 'Gagal menghapus surat di server.',
    );
  }

  Future<LetterDocument?> verifyQrToken(String token) async {
    String clean = token.trim();
    if (clean.contains('token=')) {
      clean = clean.split('token=').last.split('&').first;
    }
    final remote = await _apiService.verifyQrToken(clean);
    if (remote != null) {
      _isApiConnected = true;
      return remote;
    }
    // Offline/cache lookup only when matching exact cached record
    return _docs.where((d) {
      return d.qrToken.toLowerCase() == clean.toLowerCase() ||
          d.id.toLowerCase() == clean.toLowerCase() ||
          d.regNumber.toLowerCase() == clean.toLowerCase();
    }).firstOrNull;
  }

  // ── Security Logs ────────────────────────────────────────────────────────
  List<SecurityScanLog> getSecurityLogs() => List.unmodifiable(_securityLogs);

  Future<bool> addSecurityLog(SecurityScanLog log) async {
    _securityLogs.insert(0, log);
    await _saveToPrefs();
    notifyListeners();
    final synced = await _apiService.createSecurityLog(log.toJson());
    return synced;
  }
}

class SecurityScanLog {
  final String docId;
  final String title;
  final String room;
  final DateTime scannedAt;
  final bool isApproved;
  final String officerName;
  final String actionTaken;

  SecurityScanLog({
    required this.docId,
    required this.title,
    required this.room,
    required this.scannedAt,
    required this.isApproved,
    required this.officerName,
    required this.actionTaken,
  });

  Map<String, dynamic> toJson() => {
        'docId': docId,
        'title': title,
        'room': room,
        'scannedAt': scannedAt.toIso8601String(),
        'isApproved': isApproved,
        'officerName': officerName,
        'actionTaken': actionTaken,
      };

  factory SecurityScanLog.fromJson(Map<String, dynamic> json) {
    return SecurityScanLog(
      docId: json['docId'] ?? '',
      title: json['title'] ?? '',
      room: json['room'] ?? '',
      scannedAt: DateTime.tryParse(json['scannedAt'] ?? '') ?? DateTime.now(),
      isApproved: json['isApproved'] ?? false,
      officerName: json['officerName'] ?? '',
      actionTaken: json['actionTaken'] ?? '',
    );
  }
}

class UserProfile {
  final String role;
  final String name;
  final String idNum;
  final String roleLabel;
  final String dept;
  final String dutyDesc;
  final String email;

  UserProfile({
    this.role = 'sekretaris',
    required this.name,
    required this.idNum,
    required this.roleLabel,
    required this.dept,
    required this.dutyDesc,
    this.email = '',
  });

  static String labelForRole(String role) {
    switch (role) {
      case 'ketua_pelaksana':
        return 'Ketua Pelaksana';
      case 'ketua_himatif':
        return 'Ketua HIMATIF';
      case 'wadek':
        return 'Wakil Dekan I FT';
      case 'satpam':
        return 'Petugas Satpam';
      case 'publik':
        return 'Verifikasi QR';
      default:
        return 'Sekretaris Panitia';
    }
  }

  factory UserProfile.fromApiJson(Map<String, dynamic> json) {
    final role = json['role']?.toString() ?? 'sekretaris';
    return UserProfile(
      role: role,
      name: json['name']?.toString() ?? '',
      idNum: json['idNum']?.toString() ?? '',
      roleLabel: json['roleLabel']?.toString() ?? labelForRole(role),
      dept: json['dept']?.toString() ?? 'Fakultas Teknik UNTIDAR',
      dutyDesc: json['dutyDesc']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'role': role,
        'name': name,
        'idNum': idNum,
        'roleLabel': roleLabel,
        'dept': dept,
        'dutyDesc': dutyDesc,
        'email': email,
      };
}
