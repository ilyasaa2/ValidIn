import 'package:dio/dio.dart';
import '../models/letter_document.dart';

class ApiResponse<T> {
  final T? data;
  final String? errorMessage;
  final bool unauthorized;

  const ApiResponse({
    this.data,
    this.errorMessage,
    this.unauthorized = false,
  });

  bool get isSuccess => data != null && errorMessage == null;
}

class AuthSessionResult {
  final String token;
  final Map<String, dynamic> user;

  const AuthSessionResult({required this.token, required this.user});
}

class ApiService {
  static const String defaultProductionUrl =
      'https://validin-ten.vercel.app/api/v1';

  static String get baseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    return defaultProductionUrl;
  }

  static String get webOrigin {
    final uri = Uri.parse(baseUrl);
    final port = uri.hasPort && uri.port != 80 && uri.port != 443
        ? ':${uri.port}'
        : '';
    return '${uri.scheme}://${uri.host}$port';
  }

  final Dio _dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 12),
    headers: {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    },
  ));

  String? _authToken;

  void setAuthToken(String? token) {
    _authToken = token;
    if (token != null && token.isNotEmpty) {
      _dio.options.headers['Authorization'] = 'Bearer $token';
      _dio.options.headers['X-Client-Type'] = 'mobile';
    } else {
      _dio.options.headers.remove('Authorization');
      _dio.options.headers.remove('X-Client-Type');
    }
  }

  Options _protectedOptions() {
    final headers = <String, dynamic>{'X-Client-Type': 'mobile'};
    if (_authToken != null && _authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    return Options(headers: headers);
  }

  String _extractDioError(Object e, String fallback) {
    if (e is DioException) {
      final body = e.response?.data;
      if (body is Map && body['message'] != null) {
        return body['message'].toString();
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        return 'Tidak dapat terhubung ke server ValidIn. Periksa koneksi internet Anda.';
      }
    }
    return fallback;
  }

  bool _isUnauthorized(Object e) =>
      e is DioException && e.response?.statusCode == 401;

  // ── Auth ───────────────────────────────────────────────────────────────────
  Future<ApiResponse<AuthSessionResult>> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final res = await _dio.post('/auth/login', data: {
        'identifier': identifier.trim(),
        'password': password,
      });
      if (res.statusCode == 200 && res.data['data'] != null) {
        final data = Map<String, dynamic>.from(res.data['data']);
        return ApiResponse(
          data: AuthSessionResult(
            token: data['token']?.toString() ?? '',
            user: Map<String, dynamic>.from(data['user'] ?? {}),
          ),
        );
      }
      return const ApiResponse(errorMessage: 'Gagal masuk ke sistem.');
    } catch (e) {
      return ApiResponse(
        errorMessage: _extractDioError(e, 'NPM/NIP atau PIN tidak sesuai.'),
        unauthorized: _isUnauthorized(e),
      );
    }
  }

  Future<ApiResponse<AuthSessionResult>> registerStudent({
    required String name,
    required String npm,
    required String password,
    String role = 'sekretaris',
  }) async {
    try {
      final res = await _dio.post('/auth/register', data: {
        'name': name.trim(),
        'npm': npm.trim(),
        'password': password,
        'role': role,
      });
      if ((res.statusCode == 201 || res.statusCode == 200) &&
          res.data['data'] != null) {
        final data = Map<String, dynamic>.from(res.data['data']);
        return ApiResponse(
          data: AuthSessionResult(
            token: data['token']?.toString() ?? '',
            user: Map<String, dynamic>.from(data['user'] ?? {}),
          ),
        );
      }
      return const ApiResponse(errorMessage: 'Pendaftaran akun gagal.');
    } catch (e) {
      return ApiResponse(
        errorMessage: _extractDioError(e, 'Gagal mendaftarkan akun mahasiswa.'),
      );
    }
  }

  // ── Documents ──────────────────────────────────────────────────────────────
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

  Future<LetterDocument?> verifyQrToken(String token) async {
    try {
      final clean = Uri.encodeComponent(token.trim());
      final res = await _dio.get('/verification/$clean');
      if (res.statusCode == 200 && res.data['data'] != null) {
        final d = Map<String, dynamic>.from(res.data['data']);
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
          qrToken: d['token']?.toString() ?? token,
          dispositionNote: d['dispositionNote']?.toString() ?? '',
        );
      }
    } catch (_) {}
    return null;
  }

  Future<ApiResponse<LetterDocument>> submitDocument(
      Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post(
        '/documents',
        data: payload,
        options: _protectedOptions(),
      );
      if (res.statusCode == 201 && res.data['data'] != null) {
        return ApiResponse(
          data: LetterDocument.fromJson(
              Map<String, dynamic>.from(res.data['data'])),
        );
      }
      return const ApiResponse(errorMessage: 'Gagal menyimpan surat ke server.');
    } catch (e) {
      return ApiResponse(
        errorMessage: _extractDioError(e, 'Gagal mengirim pengajuan ke server.'),
        unauthorized: _isUnauthorized(e),
      );
    }
  }

  Future<ApiResponse<LetterDocument>> approveDocument(
    String id,
    String role, {
    String? dispositionNote,
  }) async {
    try {
      final res = await _dio.post(
        '/documents/$id/approve',
        data: {
          'role': role,
          'dispositionNote': dispositionNote,
        },
        options: _protectedOptions(),
      );
      if (res.statusCode == 200 && res.data['data'] != null) {
        return ApiResponse(
          data: LetterDocument.fromJson(
              Map<String, dynamic>.from(res.data['data'])),
        );
      }
      return const ApiResponse(errorMessage: 'Gagal mengesahkan surat.');
    } catch (e) {
      return ApiResponse(
        errorMessage: _extractDioError(e, 'Gagal memproses pengesahan di server.'),
        unauthorized: _isUnauthorized(e),
      );
    }
  }

  Future<ApiResponse<LetterDocument>> rejectDocument(
    String id,
    String role,
    String reason,
  ) async {
    try {
      final res = await _dio.post(
        '/documents/$id/reject',
        data: {
          'role': role,
          'reason': reason,
        },
        options: _protectedOptions(),
      );
      if (res.statusCode == 200 && res.data['data'] != null) {
        return ApiResponse(
          data: LetterDocument.fromJson(
              Map<String, dynamic>.from(res.data['data'])),
        );
      }
      return const ApiResponse(errorMessage: 'Gagal mengembalikan revisi.');
    } catch (e) {
      return ApiResponse(
        errorMessage: _extractDioError(e, 'Gagal mengirim permintaan revisi.'),
        unauthorized: _isUnauthorized(e),
      );
    }
  }

  Future<ApiResponse<bool>> deleteDocument(String id) async {
    try {
      final res = await _dio.delete(
        '/documents/$id',
        options: _protectedOptions(),
      );
      final ok = res.statusCode == 200 || res.statusCode == 204;
      return ApiResponse(data: ok);
    } catch (e) {
      return ApiResponse(
        errorMessage: _extractDioError(e, 'Gagal menghapus dokumen di server.'),
        unauthorized: _isUnauthorized(e),
      );
    }
  }

  Future<ApiResponse<LetterDocument>> updateDocument(
      String id, Map<String, dynamic> data) async {
    try {
      final res = await _dio.put(
        '/documents/$id',
        data: data,
        options: _protectedOptions(),
      );
      if (res.statusCode == 200 && res.data['data'] != null) {
        return ApiResponse(
          data: LetterDocument.fromJson(
              Map<String, dynamic>.from(res.data['data'])),
        );
      }
      return const ApiResponse(errorMessage: 'Gagal memperbarui dokumen.');
    } catch (e) {
      return ApiResponse(
        errorMessage: _extractDioError(e, 'Gagal memperbarui surat di server.'),
        unauthorized: _isUnauthorized(e),
      );
    }
  }

  // ── Security Logs ──────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>?> fetchSecurityLogs() async {
    try {
      final res = await _dio.get('/security-logs');
      if (res.statusCode == 200 && res.data['data'] != null) {
        return (res.data['data'] as List)
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return null;
  }

  Future<bool> createSecurityLog(Map<String, dynamic> log) async {
    try {
      final res = await _dio.post(
        '/security-logs',
        data: log,
        options: _protectedOptions(),
      );
      return res.statusCode == 201 || res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
