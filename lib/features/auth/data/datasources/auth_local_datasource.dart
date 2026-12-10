import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/storage/secure_storage.dart';

abstract class AuthLocalDataSource {
  Future<void> saveAuthTokens(String accessToken, String refreshToken);
  Future<String?> getAccessToken();
  Future<String?> getRefreshToken();
  Future<void> saveUserId(String userId);
  Future<String?> getUserId();
  Future<void> clearAuthData();
  Future<void> setOnboardingComplete(bool complete);
  Future<bool> isOnboardingComplete();
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  final SharedPreferences _prefs;
  final SecureStorage _secureStorage;

  AuthLocalDataSourceImpl(this._prefs, this._secureStorage);

  static const String _onboardingKey = 'onboarding_complete';

  @override
  Future<void> saveAuthTokens(String accessToken, String refreshToken) async {
    await _secureStorage.saveAuthTokens(accessToken, refreshToken);
  }

  @override
  Future<String?> getAccessToken() async {
    return _secureStorage.getAccessToken();
  }

  @override
  Future<String?> getRefreshToken() async {
    return _secureStorage.getRefreshToken();
  }

  @override
  Future<void> saveUserId(String userId) async {
    await _secureStorage.saveUserId(userId);
  }

  @override
  Future<String?> getUserId() async {
    return _secureStorage.getUserId();
  }

  @override
  Future<void> clearAuthData() async {
    await _secureStorage.clearAuthTokens();
    await _prefs.remove(_onboardingKey);
  }

  @override
  Future<void> setOnboardingComplete(bool complete) async {
    await _prefs.setBool(_onboardingKey, complete);
  }

  @override
  Future<bool> isOnboardingComplete() async {
    return _prefs.getBool(_onboardingKey) ?? false;
  }
}