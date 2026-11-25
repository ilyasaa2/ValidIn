import 'package:dio/dio.dart';
import '../models/letter_document.dart';

class ApiService {
  // Point to Microservices API Gateway (Port 8000)
  // 10.0.2.2 for Android Emulator, 127.0.0.1 / localhost for desktop/web
  static const String baseUrl = 'http://10.0.2.2:8000/api/v1';
  final Dio _dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 4),
    receiveTimeout: const Duration(seconds: 4),
    headers: {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    },
  ));

  // Fallback in-memory data if API Gateway is offline during offline testing
  final List<LetterDocument> _mockDocs = [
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
      dispositionNote: 'ACC dt 23/9/26: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.',
      secretaryApproval: ApprovalStage(by: 'Hanif Abdillah Alatas', npmOrNip: '2420506041', at: '9 Sep 2026'),
      pelaksanaApproval: ApprovalStage(by: 'Emannuel Henji Pratama Putra', npmOrNip: '2505060012', at: '9 Sep 2026'),
      ketuaApproval: ApprovalStage(by: 'Naufal Miftakhul Siddiq', npmOrNip: '2440506060', at: '10 Sep 2026'),
      pembinaApproval: ApprovalStage(by: 'Dr. Sigit Iswahyudi, S.T., M.T.', npmOrNip: '197510302021211005', at: '23 Sep 2026'),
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
      status: 'menunggu_pembina',
      qrToken: '3c71a99b-f722-4882-a901-b208941bc391',
      dispositionNote: '',
      secretaryApproval: ApprovalStage(by: 'Hanif Abdillah Alatas', npmOrNip: '2420506041', at: '18 Sep 2026'),
      pelaksanaApproval: ApprovalStage(by: 'Emannuel Henji Pratama Putra', npmOrNip: '2505060012', at: '18 Sep 2026'),
      ketuaApproval: ApprovalStage(by: 'Naufal Miftakhul Siddiq', npmOrNip: '2440506060', at: '19 Sep 2026'),
    ),
  ];

  // 1. Fetch all documents
  Future<List<LetterDocument>> fetchDocuments() async {
    try {
      final res = await _dio.get('/documents');
      if (res.statusCode == 200 && res.data['data'] != null) {
        return (res.data['data'] as List)
            .map((j) => LetterDocument.fromJson(j))
            .toList();
      }
    } catch (_) {
      // Fallback to local offline cache
    }
    return _mockDocs;
  }

  // 2. Public QR Verification (<50ms Satpam Service)
  Future<LetterDocument?> verifyQrToken(String token) async {
    try {
      final res = await _dio.get('/verification/$token');
      if (res.statusCode == 200 && res.data['data'] != null) {
        return LetterDocument.fromJson(res.data['data']);
      }
    } catch (_) {
      // Local fallback lookup
      for (final doc in _mockDocs) {
        if (doc.qrToken == token) return doc;
      }
    }
    return null;
  }

  // 3. Submit new document
  Future<LetterDocument?> submitDocument(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post('/documents', data: payload);
      if (res.statusCode == 201 && res.data['data'] != null) {
        return LetterDocument.fromJson(res.data['data']);
      }
    } catch (_) {
      // Add to local mock
      final newDoc = LetterDocument(
        id: 'DOC-M-${DateTime.now().millisecondsSinceEpoch}',
        regNumber: '${100 + _mockDocs.length}/E/PM/HIMATIF/UNTIDAR/X/2026',
        title: payload['title'] ?? 'Surat Permohonan Izin ${payload['location']}',
        type: payload['type'] ?? 'Peminjaman Fasilitas Kampus',
        eventName: payload['eventName'] ?? '',
        location: payload['location'] ?? '',
        eventDate: payload['eventDate'] ?? '',
        eventTime: payload['eventTime'] ?? '',
        submitterName: 'Emannuel Henji Pratama Putra',
        contactPerson: payload['contactPerson'] ?? '',
        status: 'menunggu_pelaksana',
        qrToken: '',
        dispositionNote: '',
        secretaryApproval: ApprovalStage(by: 'Hanif Abdillah Alatas', npmOrNip: '2420506041', at: 'Hari ini'),
      );
      _mockDocs.insert(0, newDoc);
      return newDoc;
    }
    return null;
  }

  // 4. Approve document (State Machine)
  Future<LetterDocument?> approveDocument(String id, String role, {String? dispositionNote}) async {
    try {
      final res = await _dio.post('/documents/$id/approve', data: {
        'role': role,
        'dispositionNote': dispositionNote,
      });
      if (res.statusCode == 200 && res.data['data'] != null) {
        return LetterDocument.fromJson(res.data['data']);
      }
    } catch (_) {
      // Offline fallback handling handled in LocalStore
    }
    return null;
  }

  // 5. Reject / Revise document
  Future<LetterDocument?> rejectDocument(String id, String role, String reason) async {
    try {
      final res = await _dio.post('/documents/$id/reject', data: {
        'role': role,
        'reason': reason,
      });
      if (res.statusCode == 200 && res.data['data'] != null) {
        return LetterDocument.fromJson(res.data['data']);
      }
    } catch (_) {}
    return null;
  }

  // 6. Delete document
  Future<bool> deleteDocument(String id) async {
    try {
      final res = await _dio.delete('/documents/$id');
      return res.statusCode == 200;
    } catch (_) {
      _mockDocs.removeWhere((d) => d.id == id);
      return true;
    }
  }

  // 7. Update / In-place edit document
  Future<LetterDocument?> updateDocument(String id, Map<String, dynamic> data) async {
    try {
      final res = await _dio.put('/documents/$id', data: data);
      if (res.statusCode == 200 && res.data['data'] != null) {
        return LetterDocument.fromJson(res.data['data']);
      }
    } catch (_) {}
    return null;
  }
}
