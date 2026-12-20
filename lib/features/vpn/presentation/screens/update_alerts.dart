import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:neos/core/appearance.dart';

class UpdateAlerts {
  final plugin = FlutterLocalNotificationsPlugin();
  static const payload = 'neos.app.update';
  static const lastKey = 'neos.update.notified';
  static const id = 23230;
  bool active = true;

  Future<void> start(void Function() open) async {
    try {
      await plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (event) {
          if (active && event.payload == payload) open();
        },
      );
      final launch = await plugin.getNotificationAppLaunchDetails();
      if (active &&
          launch?.didNotificationLaunchApp == true &&
          launch?.notificationResponse?.payload == payload)
        open();
    } catch (_) {
      // The in-app prompt also works without the notification plugin.
    }
  }

  Future<void> show(int build, String version) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!active || prefs.getInt(lastKey) == build) return;
      final android = plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return;
      if (await android.areNotificationsEnabled() != true) {
        if (prefs.getBool('neos.update.asked') == true || !active) return;
        await prefs.setBool('neos.update.asked', true);
        if (await android.requestNotificationsPermission() != true) return;
      }
      if (!active) return;
      await plugin.show(
        id,
        tr('Доступно обновление НЕОСЬ', 'NEOS update available'),
        tr(
          'Версия $version · $build. Нажмите, чтобы открыть обновление.',
          'Version $version · $build. Tap to view the update.',
        ),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'neos_app_updates',
            tr('Обновления приложения', 'App updates'),
            importance: Importance.high,
            priority: Priority.high,
            onlyAlertOnce: true,
          ),
        ),
        payload: payload,
      );
      await prefs.setInt(lastKey, build);
    } catch (_) {
      // Refusing notifications must never block the VPN.
    }
  }
}
