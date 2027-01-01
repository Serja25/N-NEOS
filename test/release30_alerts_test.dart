import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/presentation/screens/update_alerts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('Release 30 notes on $platform respect permissions', () async {
      debugDefaultTargetPlatformOverride = platform;
      if (platform == TargetPlatform.android) {
        AndroidFlutterLocalNotificationsPlugin.registerWith();
      } else {
        IOSFlutterLocalNotificationsPlugin.registerWith();
      }
      const channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var allowed = false;
      final posts = <Map>[];
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c.method);
        if (c.method == 'initialize') return true;
        if (c.method == 'checkPermissions') return {'isEnabled': allowed};
        if (c.method == 'areNotificationsEnabled') return allowed;
        if (c.method == 'show') posts.add(c.arguments as Map);
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      });
      final alerts = UpdateAlerts();
      await alerts.start(() {});
      await alerts.installed('НЕОСЬ · 30', 'Сети РФ напрямую');
      expect(posts, isEmpty);
      allowed = true;
      await alerts.installed('НЕОСЬ · 30', 'Сети РФ напрямую');
      expect(posts.single['body'], 'Сети РФ напрямую');
      expect(posts.single['payload'], UpdateAlerts.newsPayload);
      expect(calls.where((m) => m.startsWith('request')), isEmpty);
      alerts.active = false;
      await alerts.installed('НЕОСЬ · 30', 'Сети РФ напрямую');
      expect(posts, hasLength(1));
    });
  }
}
