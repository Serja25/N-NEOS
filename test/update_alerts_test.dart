import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/presentation/screens/update_alerts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Android posts one alert per build and respects permission denial',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      const channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      SharedPreferences.setMockInitialValues({});
      var allowed = false;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'areNotificationsEnabled') return allowed;
        if (call.method == 'requestNotificationsPermission') return false;
        if (call.method == 'initialize') return true;
        if (call.method == 'getNotificationAppLaunchDetails') {
          return {'notificationLaunchedApp': false};
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      });
      final alerts = UpdateAlerts();
      await alerts.start(() {});
      await alerts.show(24, '1.0.8');
      await alerts.show(24, '1.0.8');
      expect(
        calls.where((m) => m == 'requestNotificationsPermission'),
        hasLength(1),
      );
      expect(calls, isNot(contains('show')));
      allowed = true;
      await alerts.show(24, '1.0.8');
      await alerts.show(24, '1.0.8');
      await alerts.show(25, '1.0.9');
      expect(calls.where((m) => m == 'show'), hasLength(2));
    },
  );
}

