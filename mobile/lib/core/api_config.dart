class ApiConfig {
  static const String defaultProductionUrl =
      'https://validin-ten.vercel.app/api/v1';
  static const String emulatorAndroidUrl = 'http://10.0.2.2:8000/api/v1';
  static const String localDesktopWebUrl = 'http://127.0.0.1:8000/api/v1';

  static String get baseUrl {
    const apiUrl = String.fromEnvironment('API_URL');
    if (apiUrl.isNotEmpty) return _trimTrailingSlash(apiUrl);
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    if (apiBaseUrl.isNotEmpty) return _trimTrailingSlash(apiBaseUrl);
    return defaultProductionUrl;
  }

  static String webOriginFor([String? customBaseUrl]) {
    final uri = Uri.parse(customBaseUrl ?? baseUrl);
    final host = uri.host.toLowerCase();
    // Emulator / loopback origins cannot be scanned from an external phone camera.
    if (host.isEmpty || host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2') {
      return Uri.parse(defaultProductionUrl).origin;
    }
    final port = uri.hasPort && uri.port != 80 && uri.port != 443
        ? ':${uri.port}'
        : '';
    return '${uri.scheme}://${uri.host}$port';
  }

  static String get webOrigin => webOriginFor(baseUrl);

  static String _trimTrailingSlash(String raw) =>
      raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
}
