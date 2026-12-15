// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/app.dart';

void main() {
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const App());
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    // Verify that the app loads without errors.
    expect(find.byType(MaterialApp), findsOneWidget);
    // Let the start animations run without waiting for the looping portal.
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('ПРОФИЛИ'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Привязка по почте'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('Привязать iPhone'), findsOneWidget);
    expect(find.text('Сканировать QR-код'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
