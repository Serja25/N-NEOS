import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:neos/core/appearance.dart';

class UpdateAlerts {
  final plugin = FlutterLocalNotificationsPlugin();
  static const payload = 'neos.app.update';
  static const lastKey = 'neos.update.notified';
  static const id = 23230;
  bool active = true;

  static const newsPayload = 'neos.news.31';
  Future<void> start(void Function() open, {void Function()? news}) async {
    try {
      await plugin.initialize(
        const InitializationSettings(
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (event) {
          if (active && event.payload == payload) open();
          if (active && event.payload == newsPayload) news?.call();
        },
      );
      final launch = await plugin.getNotificationAppLaunchDetails();
      if (active &&
          launch?.didNotificationLaunchApp == true &&
          launch?.notificationResponse?.payload == newsPayload) {
        news?.call();
      }
      if (active &&
          launch?.didNotificationLaunchApp == true &&
          launch?.notificationResponse?.payload == payload) {
        open();
      }
    } catch (_) {
      // The in-app prompt also works without the notification plugin.
    }
  }

  Future<void> installed(String title, String message) async {
    try {
      final ios = plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final android = plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        if ((await ios.checkPermissions())?.isEnabled != true) return;
      } else if (await android?.areNotificationsEnabled() != true) {
        return;
      }
      if (!active) return;
      await plugin.show(
        id,
        title,
        message,
        NotificationDetails(
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: false,
          ),
          android: AndroidNotificationDetails(
            'neos_app_updates',
            tr('Обновления приложения', 'App updates'),
            importance: Importance.high,
            priority: Priority.high,
            onlyAlertOnce: true,
            styleInformation: BigTextStyleInformation(message),
          ),
        ),
        payload: newsPayload,
      );
    } catch (_) {
      /* In-app release notes remain available without notifications. */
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
      final ios = plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        if (await ios.requestPermissions(alert: true, sound: true) != true) {
          return;
        }
      } else if (android == null) {
        return;
      } else if (await android.areNotificationsEnabled() != true) {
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
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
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
