import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/stores.dart';

class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? secureStorage})
      : _secure = secureStorage ?? const FlutterSecureStorage();

  static const _secureKey = 'validin_secure_bearer_token_v4';
  static const _legacyPrefsKey = 'validin_mobile_token_v2';

  final FlutterSecureStorage _secure;

  @override
  Future<String?> readToken() async {
    try {
      final token = await _secure.read(key: _secureKey);
      if (token != null && token.isNotEmpty) {
        await _purgeLegacyPrefsToken();
        return token;
      }
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(_legacyPrefsKey);
      if (legacy != null && legacy.isNotEmpty) {
        await _secure.write(key: _secureKey, value: legacy);
        await prefs.remove(_legacyPrefsKey);
        return legacy;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveToken(String token) async {
    await _secure.write(key: _secureKey, value: token);
    await _purgeLegacyPrefsToken();
  }

  @override
  Future<void> clearToken() async {
    try {
      await _secure.delete(key: _secureKey);
    } catch (_) {}
    await _purgeLegacyPrefsToken();
  }

  Future<void> _purgeLegacyPrefsToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_legacyPrefsKey)) {
        await prefs.remove(_legacyPrefsKey);
      }
    } catch (_) {}
  }
}

class PrefsKeyValueStore implements KeyValueStore {
  @override
  Future<String?> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  @override
  Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}
