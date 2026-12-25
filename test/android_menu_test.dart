import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/app.dart';
import 'package:neos/core/appearance.dart';
import 'package:neos/features/vpn/presentation/screens/mini_games.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Android menu hides game, persists it and changes language', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await loadAppearance();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> waitPage() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    Future<void> start() async {
      await tester.pumpWidget(const App());
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await waitPage();
    }

    Future<void> press(String label) async {
      if (find.text(label).evaluate().isEmpty) {
        await tester.dragUntilVisible(
          find.text(label),
          find.byType(ListView).last,
          const Offset(0, -180),
          maxIteration: 10,
        );
      }
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await waitPage();
    }

    await start();
    expect(find.byType(MiniGames), findsOneWidget);
    await tester.tap(find.byKey(const Key('server-picker')));
    await waitPage();
    expect(find.text('Выбор сервера'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await waitPage();
    await tester.tap(find.byKey(const Key('settings')));
    await waitPage();
    await press('Игровой режим');
    expect(gameMode, isFalse);
    expect(find.text('Выбор игры'), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getBool('neos.game'),
      isFalse,
    );
    await press('Язык');
    await press('English');
    expect(english, isTrue);
    await press('Done');
    expect(find.byType(MiniGames), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    gameMode = true;
    english = false;
    await loadAppearance();
    await start();
    expect(gameMode, isFalse);
    expect(english, isTrue);
    expect(find.byType(MiniGames), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
