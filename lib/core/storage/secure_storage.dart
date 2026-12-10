import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  final FlutterSecureStorage _storage;

  SecureStorage(this._storage);

  // Auth tokens
  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _userIdKey = 'user_id';

  Future<void> saveAccessToken(String token) async {
    await _storage.write(key: _accessTokenKey, value: token);
  }

  Future<String?> getAccessToken() async {
    return _storage.read(key: _accessTokenKey);
  }

  Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: _refreshTokenKey, value: token);
  }

  Future<String?> getRefreshToken() async {
    return _storage.read(key: _refreshTokenKey);
  }

  Future<void> saveUserId(String userId) async {
    await _storage.write(key: _userIdKey, value: userId);
  }

  Future<String?> getUserId() async {
    return _storage.read(key: _userIdKey);
  }

  Future<void> saveAuthTokens(String accessToken, String refreshToken) async {
    await Future.wait([
      saveAccessToken(accessToken),
      saveRefreshToken(refreshToken),
    ]);
  }

  Future<void> clearAuthTokens() async {
    await Future.wait([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
      _storage.delete(key: _userIdKey),
    ]);
  }

  // Biometric
  static const String _biometricEnabledKey = 'biometric_enabled';
  static const String _biometricUserIdKey = 'biometric_user_id';

  Future<void> setBiometricEnabled(bool enabled, {String? userId}) async {
    await _storage.write(key: _biometricEnabledKey, value: enabled.toString());
    if (userId != null) {
      await _storage.write(key: _biometricUserIdKey, value: userId);
    }
  }

  Future<bool> isBiometricEnabled() async {
    final value = await _storage.read(key: _biometricEnabledKey);
    return value == 'true';
  }

  Future<String?> getBiometricUserId() async {
    return _storage.read(key: _biometricUserIdKey);
  }

  Future<void> clearBiometric() async {
    await Future.wait([
      _storage.delete(key: _biometricEnabledKey),
      _storage.delete(key: _biometricUserIdKey),
    ]);
  }

  // VPN Config cache
  static const String _vpnConfigPrefix = 'vpn_config_';

  Future<void> cacheVPNConfig(String serverId, String config) async {
    await _storage.write(key: '$_vpnConfigPrefix$serverId', value: config);
  }

  Future<String?> getCachedVPNConfig(String serverId) async {
    return _storage.read(key: '$_vpnConfigPrefix$serverId');
  }

  Future<void> clearVPNConfigs() async {
    final allKeys = await _storage.readAll();
    final vpnKeys = allKeys.keys.where((k) => k.startsWith(_vpnConfigPrefix));
    for (final key in vpnKeys) {
      await _storage.delete(key: key);
    }
  }

  // Generic secure storage
  Future<void> write(String key, String value) async {
    await _storage.write(key: key, value: value);
  }

  Future<String?> read(String key) async {
    return _storage.read(key: key);
  }

  Future<void> delete(String key) async {
    await _storage.delete(key: key);
  }

  Future<void> deleteAll() async {
    await _storage.deleteAll();
  }
}