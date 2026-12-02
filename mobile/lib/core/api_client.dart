import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    String? baseUrl,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 12),
    this.onUnauthorized,
  })  : baseUrl = baseUrl ?? ApiConfig.baseUrl,
        _http = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _http;
  final Duration timeout;
  void Function()? onUnauthorized;
  String? token;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool protected = false,
  }) =>
      _send('GET', path, query: query, protected: protected);

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    bool protected = true,
    bool suppressUnauthorizedHook = false,
  }) =>
      _send(
        'POST',
        path,
        body: body,
        protected: protected,
        suppressUnauthorizedHook: suppressUnauthorizedHook,
      );

  Future<Map<String, dynamic>> put(
    String path,
    Map<String, dynamic> body, {
    bool protected = true,
  }) =>
      _send('PUT', path, body: body, protected: protected);

  Future<Map<String, dynamic>> delete(
    String path, {
    bool protected = true,
  }) =>
      _send('DELETE', path, protected: protected);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool protected = false,
    bool suppressUnauthorizedHook = false,
  }) async {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final parsed = Uri.parse('$baseUrl$normalizedPath');
    final uri = (query != null && query.isNotEmpty)
        ? parsed.replace(queryParameters: {...parsed.queryParameters, ...query})
        : parsed;

    final req = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';

    if (protected) {
      req.headers['X-Client-Type'] = 'mobile';
    }
    if (token != null && token!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) {
      req.body = jsonEncode(body);
    }

    final http.Response res;
    try {
      res = await http.Response.fromStream(
        await _http.send(req).timeout(timeout),
      );
    } on TimeoutException {
      throw const NetworkException(
        'Server ValidIn tidak merespons hingga batas waktu 12 detik.',
      );
    } on http.ClientException {
      throw const NetworkException();
    } catch (e) {
      if (e is ApiException) rethrow;
      throw const NetworkException();
    }

    return _decode(res, suppressUnauthorizedHook: suppressUnauthorizedHook);
  }

  Map<String, dynamic> _decode(
    http.Response res, {
    bool suppressUnauthorizedHook = false,
  }) {
    Map<String, dynamic> jsonBody = {};
    if (res.bodyBytes.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          jsonBody = Map<String, dynamic>.from(decoded);
        } else if (decoded is Map) {
          jsonBody = decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
    }

    final status = res.statusCode;
    if (status >= 200 && status < 300) {
      jsonBody['_httpStatus'] = status;
      return jsonBody;
    }

    final serverMsg = jsonBody['message']?.toString().trim();
    final errors = _parseFieldErrors(jsonBody['errors']);

    switch (status) {
      case 401:
        if (!suppressUnauthorizedHook) {
          token = null;
          onUnauthorized?.call();
        }
        throw UnauthorizedException(
          serverMsg?.isNotEmpty == true
              ? serverMsg!
              : 'Sesi tidak valid, silakan login kembali.',
        );
      case 403:
        throw ForbiddenException(
          serverMsg?.isNotEmpty == true
              ? serverMsg!
              : 'Akun Anda tidak memiliki izin untuk melakukan tindakan ini.',
        );
      case 404:
        throw NotFoundException(
          serverMsg?.isNotEmpty == true
              ? serverMsg!
              : 'Data dokumen tidak ditemukan.',
        );
      case 409:
        throw ConflictException(
          serverMsg?.isNotEmpty == true
              ? serverMsg!
              : 'Jadwal atau data bentrok dengan pengajuan lain.',
          errors: errors,
        );
      case 400:
      case 422:
        throw ValidationException(
          serverMsg?.isNotEmpty == true
              ? serverMsg!
              : 'Periksa kembali isian formulir.',
          errors: errors,
        );
      case 429:
        final retryHeader = res.headers['retry-after'];
        final retrySeconds = (retryHeader != null
                ? int.tryParse(retryHeader)
                : null) ??
            (jsonBody['retryAfter'] is num
                ? (jsonBody['retryAfter'] as num).toInt()
                : null);
        throw RateLimitException(
          serverMsg?.isNotEmpty == true
              ? serverMsg!
              : 'Terlalu banyak permintaan. Silakan tunggu ${retrySeconds ?? 60} detik.',
          retryAfterSeconds: retrySeconds,
        );
      default:
        if (status >= 500) {
          throw ServerException(
            serverMsg?.isNotEmpty == true
                ? serverMsg!
                : 'Terjadi galat internal pada server ($status).',
            status,
          );
        }
        throw ServerException(
          serverMsg?.isNotEmpty == true
              ? serverMsg!
              : 'Permintaan ditolak dengan status HTTP $status.',
          status,
        );
    }
  }

  Map<String, List<String>> _parseFieldErrors(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <String, List<String>>{};
    raw.forEach((key, value) {
      final k = key.toString();
      if (value is List) {
        final msgs = value.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
        if (msgs.isNotEmpty) out[k] = msgs;
      } else if (value != null) {
        final msg = value.toString();
        if (msg.isNotEmpty) out[k] = [msg];
      }
    });
    return out;
  }

  void close() => _http.close();
}
