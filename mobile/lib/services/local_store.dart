import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/letter_document.dart';
import 'api_service.dart';

/// Persistent local store backed by SharedPreferences with live API Gateway sync.
/// Falls back seamlessly to local cache when the backend server is offline.
class LocalStore extends ChangeNotifier {
  static final LocalStore _instance = LocalStore._internal();
  factory LocalStore() => _instance;
  LocalStore._internal();

  static const _docsPrefsKey = 'validin_mobile_docs_v1';
  static const _rolePrefsKey = 'validin_mobile_role_v1';
  static const _logsPrefsKey = 'validin_mobile_logs_v1';

  final ApiService _apiService = ApiService();
  ApiService get apiService => _apiService;
  bool _isApiConnected = false;
  bool get isApiConnected => _isApiConnected;
  bool _initialized = false;

  String _currentRole = 'sekretaris';

  final List<LetterDocument> _docs = [
    LetterDocument(
      id: 'DOC-UNTIDAR-026A',
      regNumber: '026.a/E/PM/HIMATIF/UNTIDAR/IX/2026',
      title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
      location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
      eventDate: 'Minggu dan Sabtu, 27 September & 3 Oktober 2026',
      eventTime: '06.00 - 16.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      contactPerson: '+62 851-8470-9553 (Ilyasa)',
      status: 'disetujui',
      qrToken: '7e4b2d19-8663-4871-9f93-c4083a48e89f',
      dispositionNote:
          'ACC dt 23/9/26: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.',
      secretaryApproval: ApprovalStage(
          by: 'Hanif Abdillah Alatas', npmOrNip: '2420506041', at: '9 Sep 2026'),
      pelaksanaApproval: ApprovalStage(
          by: 'Emannuel Henji Pratama Putra',
          npmOrNip: '2505060012',
          at: '9 Sep 2026'),
      ketuaApproval: ApprovalStage(
          by: 'Naufal Miftakhul Siddiq',
          npmOrNip: '2440506060',
          at: '10 Sep 2026'),
      pembinaApproval: ApprovalStage(
          by: 'Dr. Sigit Iswahyudi, S.T., M.T.',
          npmOrNip: '197510302021211005',
          at: '23 Sep 2026'),
    ),
    LetterDocument(
      id: 'DOC-UNTIDAR-026B',
      regNumber: '026.b/E/PM/HIMATIF/UNTIDAR/IX/2026',
      title: 'Surat Permohonan Peminjaman Sound dan 2 Buah Mikrofon',
      type: 'Peminjaman Fasilitas / Alat',
      eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
      location: 'Gedung FT 03 Lantai 3 Ruang Auditorium',
      eventDate: 'Sabtu, 24 Oktober 2026',
      eventTime: '08.00 - 15.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      contactPerson: '+62 851-8470-9553 (Ilyasa)',
      status: 'menunggu_ketua',
      qrToken: 'f1029384-a829-4109-8472-918237465019',
      dispositionNote: '',
      secretaryApproval: ApprovalStage(
          by: 'Hanif Abdillah Alatas', npmOrNip: '2420506041', at: '24 Sep 2026'),
      pelaksanaApproval: ApprovalStage(
          by: 'Emannuel Henji Pratama Putra',
          npmOrNip: '2505060012',
          at: '24 Sep 2026'),
    ),
  ];

  final List<SecurityScanLog> _securityLogs = [
    SecurityScanLog(
      docId: 'DOC-UNTIDAR-026A',
      title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
      room: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
      scannedAt: DateTime.now().subtract(const Duration(hours: 2)),
      isApproved: true,
      officerName: 'Sutrisno (Satpam FT)',
      actionTaken: 'Kunci Ruang Kelas Diserahkan',
    ),
  ];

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
      final savedRole = prefs.getString(_rolePrefsKey);
      if (savedRole != null && savedRole.isNotEmpty) {
        _currentRole = savedRole;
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
    } catch (_) {
      // Safe no-op in widget test environments without platform storage
    }
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_rolePrefsKey, _currentRole);
      await prefs.setString(
          _docsPrefsKey, jsonEncode(_docs.map((d) => d.toJson()).toList()));
      await prefs.setString(_logsPrefsKey,
          jsonEncode(_securityLogs.map((l) => l.toJson()).toList()));
    } catch (_) {}
  }

  // ── Role ─────────────────────────────────────────────────────────────────
  String get currentRole => _currentRole;
  void setRole(String role) {
    _currentRole = role;
    _saveToPrefs();
    notifyListeners();
  }

  UserProfile getProfile(String role) {
    switch (role) {
      case 'ketua_pelaksana':
        return UserProfile(
          name: 'Emannuel Henji Pratama',
          idNum: '2505060012',
          roleLabel: 'Ketua Pelaksana',
          dept: 'Panitia DigitalWave',
          dutyDesc: 'Bertanggung jawab atas penyelenggaraan teknis acara.',
        );
      case 'ketua_himatif':
        return UserProfile(
          name: 'Naufal Miftakhul Siddiq',
          idNum: '2440506060',
          roleLabel: 'Ketua HIMATIF',
          dept: 'Himpunan Mahasiswa TIF',
          dutyDesc: 'Memberikan persetujuan sebagai perwakilan himpunan.',
        );
      case 'wadek':
        return UserProfile(
          name: 'Dr. Sigit Iswahyudi, S.T., M.T.',
          idNum: '197510302021211005',
          roleLabel: 'Wakil Dekan I FT',
          dept: 'Fakultas Teknik',
          dutyDesc: 'Memberikan disposisi & pengesahan resmi surat.',
        );
      case 'satpam':
        return UserProfile(
          name: 'Sutrisno',
          idNum: 'SAT-UNTIDAR-09',
          roleLabel: 'Petugas Satpam',
          dept: 'Pos Jaga Keamanan FT',
          dutyDesc: 'Memeriksa izin QR & membuka akses gedung kuliah.',
        );
      default: // sekretaris
        return UserProfile(
          name: 'Hanif Abdillah Alatas',
          idNum: '2420506041',
          roleLabel: 'Sekretaris Panitia',
          dept: 'Panitia DigitalWave',
          dutyDesc: 'Membuat & mengunggah surat permohonan resmi.',
        );
    }
  }

  // ── Docs (Local + Remote Sync) ───────────────────────────────────────────
  List<LetterDocument> getDocs() => List.unmodifiable(_docs);

  LetterDocument? getDocById(String id) {
    try {
      return _docs.firstWhere((d) => d.id == id);
    } catch (_) {
      return null;
    }
  }

  void addDoc(LetterDocument doc) {
    _docs.insert(0, doc);
    _saveToPrefs();
    notifyListeners();
  }

  void updateDoc(LetterDocument updated) {
    final idx = _docs.indexWhere((d) => d.id == updated.id);
    if (idx != -1) {
      _docs[idx] = updated;
      _saveToPrefs();
      notifyListeners();
    }
  }

  void deleteDoc(String id) {
    _docs.removeWhere((d) => d.id == id);
    _saveToPrefs();
    notifyListeners();
  }

  Future<bool> syncWithApi() async {
    try {
      final remoteDocs = await _apiService.fetchDocuments();
      if (remoteDocs != null) {
        _docs
          ..clear()
          ..addAll(remoteDocs);
        _isApiConnected = true;
        await _saveToPrefs();
        notifyListeners();
        return true;
      }
    } catch (_) {}
    _isApiConnected = false;
    notifyListeners();
    return false;
  }

  Future<LetterDocument> submitDoc(
      LetterDocument localDoc, Map<String, dynamic> payload) async {
    final remote = await _apiService.submitDocument(payload);
    final saved = remote != null
        ? remote.copyWith(
            attachmentName: localDoc.attachmentName,
            attachmentSizeBytes: localDoc.attachmentSizeBytes,
          )
        : localDoc;
    if (remote != null) _isApiConnected = true;
    addDoc(saved);
    return saved;
  }

  Future<LetterDocument> approveDoc(
    LetterDocument localUpdated,
    String role, {
    String? dispositionNote,
  }) async {
    updateDoc(localUpdated);
    final remote = await _apiService.approveDocument(
      localUpdated.id,
      role,
      dispositionNote: dispositionNote,
    );
    if (remote != null) {
      _isApiConnected = true;
      final merged = remote.copyWith(
        attachmentName: localUpdated.attachmentName,
        attachmentSizeBytes: localUpdated.attachmentSizeBytes,
      );
      updateDoc(merged);
      return merged;
    }
    return localUpdated;
  }

  Future<LetterDocument> rejectDoc(
    LetterDocument localUpdated,
    String role,
    String reason,
  ) async {
    updateDoc(localUpdated);
    final remote = await _apiService.rejectDocument(localUpdated.id, role, reason);
    if (remote != null) {
      _isApiConnected = true;
      updateDoc(remote);
      return remote;
    }
    return localUpdated;
  }

  Future<LetterDocument> editDoc(
      LetterDocument localUpdated, Map<String, dynamic> payload) async {
    updateDoc(localUpdated);
    final remote = await _apiService.updateDocument(localUpdated.id, payload);
    if (remote != null) {
      _isApiConnected = true;
      final merged = remote.copyWith(
        attachmentName: localUpdated.attachmentName,
        attachmentSizeBytes: localUpdated.attachmentSizeBytes,
      );
      updateDoc(merged);
      return merged;
    }
    return localUpdated;
  }

  Future<void> deleteDocRemoteOrLocal(String id) async {
    deleteDoc(id);
    final ok = await _apiService.deleteDocument(id);
    if (ok) {
      _isApiConnected = true;
      notifyListeners();
    }
  }

  Future<LetterDocument?> verifyQrToken(String token) async {
    final clean = token.trim();
    final remote = await _apiService.verifyQrToken(clean);
    if (remote != null) {
      _isApiConnected = true;
      return remote;
    }
    return _docs.where((d) {
      return d.qrToken.toLowerCase() == clean.toLowerCase() ||
          d.id.toLowerCase() == clean.toLowerCase() ||
          d.regNumber.toLowerCase() == clean.toLowerCase();
    }).firstOrNull;
  }

  // ── Security Logs ────────────────────────────────────────────────────────
  List<SecurityScanLog> getSecurityLogs() => List.unmodifiable(_securityLogs);

  void addSecurityLog(SecurityScanLog log) {
    _securityLogs.insert(0, log);
    _saveToPrefs();
    notifyListeners();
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
  final String name;
  final String idNum;
  final String roleLabel;
  final String dept;
  final String dutyDesc;
  UserProfile(
      {required this.name,
      required this.idNum,
      required this.roleLabel,
      required this.dept,
      required this.dutyDesc});
}
