import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PreferencesStorage {
  final SharedPreferences _prefs;

  PreferencesStorage(this._prefs);

  // Theme
  static const String _themeModeKey = 'theme_mode';

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setInt(_themeModeKey, mode.index);
  }

  ThemeMode getThemeMode() {
    final index = _prefs.getInt(_themeModeKey) ?? ThemeMode.system.index;
    return ThemeMode.values[index];
  }

  // Locale
  static const String _localeKey = 'locale';

  Future<void> setLocale(String locale) async {
    await _prefs.setString(_localeKey, locale);
  }

  String getLocale() {
    return _prefs.getString(_localeKey) ?? 'ru';
  }

  // Auto Connect
  static const String _autoConnectKey = 'auto_connect';

  Future<void> setAutoConnect(bool enabled) async {
    await _prefs.setBool(_autoConnectKey, enabled);
  }

  bool getAutoConnect() {
    return _prefs.getBool(_autoConnectKey) ?? true;
  }

  // Kill Switch
  static const String _killSwitchKey = 'kill_switch';

  Future<void> setKillSwitch(bool enabled) async {
    await _prefs.setBool(_killSwitchKey, enabled);
  }

  bool getKillSwitch() {
    return _prefs.getBool(_killSwitchKey) ?? true;
  }

  // Push Notification preferences
  static const String _pushEnabledKey = 'push_enabled';
  static const String _pushExpiryKey = 'push_expiry';
  static const String _pushConnectionKey = 'push_connection';
  static const String _pushPromoKey = 'push_promo';

  Future<void> setPushEnabled(bool enabled) async {
    await _prefs.setBool(_pushEnabledKey, enabled);
  }

  bool getPushEnabled() {
    return _prefs.getBool(_pushEnabledKey) ?? true;
  }

  Future<void> setPushExpiryReminders(bool enabled) async {
    await _prefs.setBool(_pushExpiryKey, enabled);
  }

  bool getPushExpiryReminders() {
    return _prefs.getBool(_pushExpiryKey) ?? true;
  }

  Future<void> setPushConnectionAlerts(bool enabled) async {
    await _prefs.setBool(_pushConnectionKey, enabled);
  }

  bool getPushConnectionAlerts() {
    return _prefs.getBool(_pushConnectionKey) ?? true;
  }

  Future<void> setPushPromoNotifications(bool enabled) async {
    await _prefs.setBool(_pushPromoKey, enabled);
  }

  bool getPushPromoNotifications() {
    return _prefs.getBool(_pushPromoKey) ?? false;
  }

  // Favorites
  static const String _favoritesKey = 'favorite_servers';

  Future<void> addFavoriteServer(String serverId) async {
    final favorites = getFavoriteServers();
    if (!favorites.contains(serverId)) {
      favorites.add(serverId);
      await _prefs.setStringList(_favoritesKey, favorites);
    }
  }

  Future<void> removeFavoriteServer(String serverId) async {
    final favorites = getFavoriteServers();
    favorites.remove(serverId);
    await _prefs.setStringList(_favoritesKey, favorites);
  }

  List<String> getFavoriteServers() {
    return _prefs.getStringList(_favoritesKey) ?? [];
  }

  bool isFavoriteServer(String serverId) {
    return getFavoriteServers().contains(serverId);
  }

  // Recent servers
  static const String _recentKey = 'recent_servers';
  static const int _maxRecent = 5;

  Future<void> addRecentServer(String serverId) async {
    final recent = getRecentServers();
    recent.remove(serverId);
    recent.insert(0, serverId);
    if (recent.length > _maxRecent) {
      recent.removeRange(_maxRecent, recent.length);
    }
    await _prefs.setStringList(_recentKey, recent);
  }

  List<String> getRecentServers() {
    return _prefs.getStringList(_recentKey) ?? [];
  }

  // Last selected server
  static const String _lastServerKey = 'last_server_id';

  Future<void> setLastServer(String serverId) async {
    await _prefs.setString(_lastServerKey, serverId);
  }

  String? getLastServer() {
    return _prefs.getString(_lastServerKey);
  }

  // Onboarding
  static const String _onboardingCompleteKey = 'onboarding_complete';

  Future<void> setOnboardingComplete(bool complete) async {
    await _prefs.setBool(_onboardingCompleteKey, complete);
  }

  bool isOnboardingComplete() {
    return _prefs.getBool(_onboardingCompleteKey) ?? false;
  }

  // App launch count
  static const String _launchCountKey = 'launch_count';

  Future<int> incrementLaunchCount() async {
    final count = _prefs.getInt(_launchCountKey) ?? 0;
    final newCount = count + 1;
    await _prefs.setInt(_launchCountKey, newCount);
    return newCount;
  }

  int getLaunchCount() {
    return _prefs.getInt(_launchCountKey) ?? 0;
  }

  // Generic
  Future<void> setString(String key, String value) async {
    await _prefs.setString(key, value);
  }

  String? getString(String key) {
    return _prefs.getString(key);
  }

  Future<void> setBool(String key, bool value) async {
    await _prefs.setBool(key, value);
  }

  bool getBool(String key, {bool defaultValue = false}) {
    return _prefs.getBool(key) ?? defaultValue;
  }

  Future<void> setInt(String key, int value) async {
    await _prefs.setInt(key, value);
  }

  int getInt(String key, {int defaultValue = 0}) {
    return _prefs.getInt(key) ?? defaultValue;
  }

  Future<void> remove(String key) async {
    await _prefs.remove(key);
  }

  Future<void> clear() async {
    await _prefs.clear();
  }
}