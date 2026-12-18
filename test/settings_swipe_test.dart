import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/app.dart';
import 'package:neos/features/vpn/presentation/screens/apple_settings.dart';
import 'package:neos/features/vpn/presentation/screens/phone_profiles_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Settings swipe dismisses only a long downward drag from the top',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      await tester.pumpWidget(const App());
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump(const Duration(seconds: 1));

      final settings = find.byKey(const Key('settings'));
      final settingsPage = find.byType(AppleSettings);
      final list = find.descendant(
        of: settingsPage,
        matching: find.byType(ListView),
      );
      Future<void> completeTransition() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      expect(find.byTooltip('Настройки'), findsOneWidget);
      expect(
        find.descendant(
          of: settings,
          matching: find.byIcon(Icons.settings_outlined),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(settings).shortestSide, greaterThanOrEqualTo(44));
      await tester.tap(settings);
      await completeTransition();
      expect(settingsPage, findsOneWidget);

      final position = tester.widget<ListView>(list).controller!.position;
      await tester.timedDrag(
        list,
        const Offset(0, -250),
        const Duration(milliseconds: 450),
      );
      await completeTransition();
      expect(position.extentBefore, greaterThan(0));
      // Pulling down in a scrolled list scrolls normally, not through to home.
      await tester.timedDrag(
        list,
        const Offset(0, 130),
        const Duration(milliseconds: 450),
      );
      await completeTransition();
      expect(settingsPage, findsOneWidget);

      position.jumpTo(position.minScrollExtent);
      await tester.pump();
      await tester.timedDrag(
        list,
        const Offset(0, 45),
        const Duration(milliseconds: 250),
      );
      await completeTransition();
      expect(settingsPage, findsOneWidget);

      await tester.tap(find.text('Профили VPN'));
      await completeTransition();
      final profiles = find.byType(PhoneProfilesScreen);
      expect(profiles, findsOneWidget);
      final profilesList = find.descendant(
        of: profiles,
        matching: find.byType(ListView),
      );
      await tester.drag(profilesList, const Offset(0, 150));
      await completeTransition();
      expect(profiles, findsOneWidget);
      Navigator.of(tester.element(profiles)).pop();
      await completeTransition();
      expect(settingsPage, findsOneWidget);

      expect(position.extentBefore, 0);
      await tester.timedDrag(
        list,
        const Offset(0, 135),
        const Duration(milliseconds: 400),
      );
      await completeTransition();
      await tester.pump(const Duration(milliseconds: 450));
      expect(settingsPage, findsNothing);
      expect(settings, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
