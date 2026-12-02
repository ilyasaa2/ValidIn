import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../models/letter_document.dart';

class ApiService {
  static String get baseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb) return 'http://localhost:8000/api/v1';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://localhost:8000/api/v1';
  }

  final Dio _dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 3),
    receiveTimeout: const Duration(seconds: 4),
    headers: {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    },
  ));

  // 1. Fetch all documents (returns null when API Gateway is unreachable)
  Future<List<LetterDocument>?> fetchDocuments() async {
    try {
      final res = await _dio.get('/documents');
      if (res.statusCode == 200 && res.data['data'] != null) {
        return (res.data['data'] as List)
            .map((j) => LetterDocument.fromJson(Map<String, dynamic>.from(j)))
            .toList();
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  // 2. Public QR Verification (<50ms Satpam Service)
  Future<LetterDocument?> verifyQrToken(String token) async {
    try {
      final res = await _dio.get('/verification/$token');
      if (res.statusCode == 200 && res.data['data'] != null) {
        return LetterDocument.fromJson(
            Map<String, dynamic>.from(res.data['data']));
      }
    } catch (_) {
      // Handled by caller fallback
    }
    return null;
  }

  // 3. Submit new document
  Future<LetterDocument?> submitDocument(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post('/documents', data: payload);
      if (res.statusCode == 201 && res.data['data'] != null) {
        return LetterDocument.fromJson(
            Map<String, dynamic>.from(res.data['data']));
      }
    } catch (_) {
      return null;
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
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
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
