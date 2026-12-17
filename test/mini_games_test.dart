import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';
import 'package:neos/features/vpn/presentation/screens/mini_games.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Puzzles respond to taps and restore selected game', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    for (final game in [1, 2]) {
      await changeAppearance(gameIndex: game);
      selectedGame = 0;
      await loadAppearance();
      expect(selectedGame, game);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              height: 155,
              child: MiniGames(key: ValueKey(game)),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('cell-0')));
      await tester.tap(find.byKey(const ValueKey('cell-1')));
      await tester.pumpAndSettle();
      expect(find.text('  ${game == 1 ? 1 : 2}'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(find.text('  0'), findsOneWidget);
    }
  });
}
