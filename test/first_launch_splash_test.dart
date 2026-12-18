import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/app.dart';
import 'package:neos/core/storage/first_launch_splash.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _splash = Key('first-launch-splash');
const _portal = Key('portal');

void _package({required DateTime installed, required DateTime updated}) {
  PackageInfo.setMockInitialValues(
    appName: 'NEOS',
    packageName: 'com.novavpn.app',
    version: '1.0.0',
    buildNumber: '4',
    buildSignature: '',
    installTime: installed,
    updateTime: updated,
  );
}

void main() {
  final mobile = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  testWidgets(
    'Fresh install gets the splash only once, without replacing the initial route',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final installed = DateTime.utc(2026, 12, 18);
      _package(
        installed: installed,
        updated: defaultTargetPlatform == TargetPlatform.iOS
            ? installed.subtract(const Duration(hours: 1))
            : installed,
      );
      final directory = Directory.systemTemp.createTempSync(
        'neos-first-launch',
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      final show = (await tester.runAsync(
        () => claimFirstLaunchSplash(supportDirectory: directory),
      ))!;
      expect(show, isTrue);
      await tester.pumpWidget(App(showFirstLaunchSplash: show));
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      expect(find.byKey(_splash), findsOneWidget);
      expect(find.text('НЕОСЬ'), findsWidgets);
      final portal = find.byKey(_portal);
      final routeElement = tester.element(portal);
      expect(portal.hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 1910));
      final splashPortal = find.byKey(const Key('first-launch-portal'));
      expect(splashPortal, findsOneWidget);
      expect(
        tester.getRect(splashPortal).center,
        tester.getRect(portal).center,
      );
      await tester.pump(const Duration(milliseconds: 390));
      expect(find.byKey(_splash), findsNothing);
      expect(tester.element(portal), same(routeElement));
      expect(portal.hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      // An in-app reset only clears preferences, not the install marker.
      SharedPreferences.setMockInitialValues({});
      final onRelaunch = (await tester.runAsync(
        () => claimFirstLaunchSplash(supportDirectory: directory),
      ))!;
      expect(onRelaunch, isFalse);
      await tester.pumpWidget(App(showFirstLaunchSplash: onRelaunch));
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      expect(find.byKey(_splash), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
    variant: mobile,
  );

  testWidgets('A replaced package and older app preferences both skip intro', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final directory = Directory.systemTemp.createTempSync('neos-update');
    final oldPrefsDirectory = Directory.systemTemp.createTempSync(
      'neos-old-prefs',
    );
    addTearDown(() => directory.deleteSync(recursive: true));
    addTearDown(() => oldPrefsDirectory.deleteSync(recursive: true));
    final installed = DateTime.utc(2026, 12, 16);
    _package(
      installed: installed,
      updated: installed.add(const Duration(days: 1)),
    );
    expect(
      await tester.runAsync(
        () => claimFirstLaunchSplash(supportDirectory: directory),
      ),
      isFalse,
    );

    SharedPreferences.setMockInitialValues({'neos.motion': 2});
    _package(installed: installed, updated: installed);
    expect(
      await tester.runAsync(
        () => claimFirstLaunchSplash(supportDirectory: oldPrefsDirectory),
      ),
      isFalse,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('neos.motion'), 2);
  }, variant: mobile);

  testWidgets('Reduced motion gets a static first-launch splash', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const App(showFirstLaunchSplash: true));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    final overlay = find.byKey(_splash);
    expect(overlay, findsOneWidget);
    expect(
      find.descendant(
        of: overlay,
        matching: find.byType(TweenAnimationBuilder<double>),
      ),
      findsNothing,
    );
    await tester.pump(const Duration(milliseconds: 2300));
    expect(overlay, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
