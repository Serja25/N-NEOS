class AppConstants {
  static const String appName = 'НЕОСЬ';
  static const String appVersion = '1.0.0';
  static const String buildNumber = '1';
  static const String appSlogan = 'ДОСТУП К ИНОМУ УРОВНЮ';

  // API
  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: 'https://150.251.143.107/api/v1',
  );
  static const String wsUrl = String.fromEnvironment(
    'WS_URL',
    defaultValue: 'wss://api.neos.local/ws',
  );

  // Timeouts
  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 60);
  static const Duration sendTimeout = Duration(seconds: 30);

  // Storage Keys
  static const String accessTokenKey = 'neos_access_token';
  static const String refreshTokenKey = 'neos_refresh_token';
  static const String userIdKey = 'neos_user_id';
  static const String localeKey = 'neos_locale';
  static const String themeModeKey = 'neos_theme_mode';
  static const String autoConnectKey = 'neos_auto_connect';
  static const String killSwitchKey = 'neos_kill_switch';
  static const String pushTokenKey = 'neos_push_token';

  // VPN
  static const String vpnInterfaceName = 'neos_vpn';
  static const int vpnMTU = 1420;
  static const Duration reconnectDelay = Duration(seconds: 5);
  static const int maxReconnectAttempts = 5;

  // Push Notifications
  static const String fcmSenderId = 'your-fcm-sender-id';
  static const String notificationChannelId = 'neos_default';
  static const String notificationChannelName = 'НЕОСЬ — Уведомления';
  static const String notificationChannelDescription = 'Уведомления о защищённом соединении и подписке';

  // Deep Links
  static const String deepLinkScheme = 'neos';
  static const String deepLinkHost = 'app.neos.io';
  static const String paymentSuccessPath = '/payment/success';
  static const String paymentFailPath = '/payment/fail';
  static const String subscriptionPath = '/subscription';
  static const String serversPath = '/servers';

  // App Links
  static const String appStoreUrl = 'https://apps.apple.com/app/neos/idXXXXXXXXX';
  static const String playStoreUrl = 'https://play.google.com/store/apps/details?id=com.neos.app';
  static const String ruStoreUrl = 'https://www.rustore.ru/app/com.neos.app';

  // Privacy & Legal
  static const String privacyPolicyUrl = 'https://neos.io/privacy';
  static const String termsOfServiceUrl = 'https://neos.io/terms';
  static const String supportEmail = 'support@neos.io';

  // Limits
  static const int maxDevices = 5;
  static const int maxFavorites = 10;
  static const int pingTimeoutMs = 5000;
}
