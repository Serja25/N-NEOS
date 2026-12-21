import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';
import 'package:neos/features/vpn/data/phone_profiles.dart';
import 'package:neos/features/vpn/presentation/screens/apple_settings.dart';
import 'package:neos/features/settings/presentation/bloc/settings_bloc.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads and saves the iOS Live Activity switch', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    const channel = MethodChannel('neos/live_activity');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final writes = <bool>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getEnabled':
          return false;
        case 'setEnabled':
          writes.add(call.arguments as bool);
          return writes.last;
      }
      fail('Unexpected method ${call.method}');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final bloc = SettingsBloc();
    addTearDown(bloc.close);
    final loaded = bloc.stream.firstWhere(
      (state) => state.status == SettingsStatus.loaded,
    );
    bloc.add(const SettingsLoad());
    expect((await loaded).dynamicIslandEnabled, isFalse);

    final changed = bloc.stream.firstWhere(
      (state) => state.dynamicIslandEnabled,
    );
    bloc.add(const SettingsUpdateDynamicIsland(true));
    expect((await changed).dynamicIslandEnabled, isTrue);
    expect(writes, [true]);
  });

  testWidgets('toggles the comet in the iPhone settings page', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final inbox = PhoneProfiles();
    addTearDown(inbox.dispose);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('neos/live_activity');
    final writes = <bool>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getEnabled') return true;
      if (call.method == 'setEnabled') {
        writes.add(call.arguments as bool);
        return writes.last;
      }
      fail('Unexpected method ${call.method}');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      MaterialApp(
        home: AppleSettings(inbox: inbox, onProfiles: () {}, onScan: () {}),
      ),
    );
    await tester.pumpAndSettle();
    final comet = find.text(
      tr('Комета в Dynamic Island', 'Dynamic Island comet'),
    );
    await tester.scrollUntilVisible(comet, 160);
    await tester.pumpAndSettle();
    await tester.ensureVisible(comet);
    await tester.pumpAndSettle();
    await tester.tap(comet);
    await tester.pumpAndSettle();
    expect(writes, [false]);
  });
}
