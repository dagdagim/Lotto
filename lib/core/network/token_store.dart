import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Holds the API access token in memory and in the platform keystore.
class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'nati_access_token';
  final FlutterSecureStorage _storage;
  String? _token;
  bool _loaded = false;

  String? get token => _token;

  Future<String?> load() async {
    if (!_loaded) {
      _token = await _storage.read(key: _key);
      _loaded = true;
    }
    return _token;
  }

  Future<void> save(String token) async {
    _token = token;
    _loaded = true;
    await _storage.write(key: _key, value: token);
  }

  Future<void> clear() async {
    _token = null;
    _loaded = true;
    await _storage.delete(key: _key);
  }
}
