sealed class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => '$runtimeType: $message';
}

class NetworkException extends ApiException {
  const NetworkException([
    super.message =
        'Tidak dapat terhubung ke server ValidIn. Periksa sinyal atau jaringan Anda.',
  ]);
}

class UnauthorizedException extends ApiException {
  const UnauthorizedException([
    super.message = 'Sesi tidak valid, silakan login kembali.',
  ]);
}

class ForbiddenException extends ApiException {
  const ForbiddenException([
    super.message = 'Akun Anda tidak memiliki wewenang untuk tindakan ini.',
  ]);
}

class NotFoundException extends ApiException {
  const NotFoundException([
    super.message = 'Data dokumen tidak ditemukan di server.',
  ]);
}

class ValidationException extends ApiException {
  final Map<String, List<String>> errors;

  const ValidationException(
    super.message, {
    this.errors = const {},
  });

  String? get firstFieldError {
    for (final list in errors.values) {
      if (list.isNotEmpty) return list.first;
    }
    return null;
  }
}

class ConflictException extends ValidationException {
  const ConflictException(
    super.message, {
    super.errors = const {},
  });
}

class RateLimitException extends ApiException {
  final int? retryAfterSeconds;

  const RateLimitException(
    super.message, {
    this.retryAfterSeconds,
  });
}

class ServerException extends ApiException {
  final int statusCode;

  const ServerException([
    super.message = 'Terjadi gangguan pada server ValidIn. Coba beberapa saat lagi.',
    this.statusCode = 500,
  ]);
}
