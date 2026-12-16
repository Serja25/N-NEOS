import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';
import 'package:neos/features/vpn/presentation/screens/portal_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Snake eats, turns, pauses and saves the record', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await loadAppearance();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 320, height: 215, child: PortalGame()),
        ),
      ),
    );
    final board = find.byKey(const Key('snake-board'));
    await tester.tap(board);
    await tester.pump(const Duration(milliseconds: 1140));
    expect(find.textContaining('РЕКОРД  1'), findsOneWidget);
    await tester.drag(board, const Offset(0, -65));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byTooltip('Продолжить'));
    await tester.pump(const Duration(milliseconds: 960));
    expect(find.byTooltip('Ещё раз'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getInt('neos.snake'), 1);
    await changeAppearance(game: false);
    await loadAppearance();
    expect(gameMode, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  });
}
