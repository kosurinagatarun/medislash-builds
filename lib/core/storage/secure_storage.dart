import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract final class SecureStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _tokenKey = 'medislash_token';
  static const _userKey = 'medislash_user';

  static Future<String?> readToken() => _storage.read(key: _tokenKey);

  static Future<void> writeToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<void> deleteToken() => _storage.delete(key: _tokenKey);

  static Future<String?> readUserJson() => _storage.read(key: _userKey);

  static Future<void> writeUserJson(String json) =>
      _storage.write(key: _userKey, value: json);

  static Future<void> deleteUserJson() => _storage.delete(key: _userKey);

  static Future<void> clearSession() async {
    await deleteToken();
    await deleteUserJson();
  }
}
