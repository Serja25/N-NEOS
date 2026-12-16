import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';
import 'package:neos/core/theme/app_theme.dart';
import 'package:neos/core/theme/portal_themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Switch and restore portal themes on a narrow phone', (tester) async {
    SharedPreferences.setMockInitialValues({'neos.color': 4});
    await loadAppearance();
    expect(palettes[palette].$1, 'Орхидея');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: SingleChildScrollView(
              child: ValueListenableBuilder<int>(
                valueListenable: appearance,
                builder: (_, rev, child) => PortalThemes(key: ValueKey(rev)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final (i, colors) in palettes.indexed) {
      final tile = find.text(colors.$1);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(palette, i);
      expect(AppTheme.darkTheme.colorScheme.primary, colors.$3);
      expect(AppTheme.darkTheme.colorScheme.secondary, colors.$4);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    }
    await changeAppearance(en: true);
    await tester.pumpAndSettle();
    expect(find.text('Quasar'), findsOneWidget);
    palette = 0;
    await loadAppearance();
    expect(palette, palettes.length - 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
