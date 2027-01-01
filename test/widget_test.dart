import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neos/features/vpn/data/vpn_service.dart';
import 'package:neos/features/vpn/presentation/bloc/vpn_bloc.dart';
// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/app.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:neos/core/appearance.dart';

void main() {
  testWidgets('Portal shows saved country and actual active VPN protocol', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final k = base64.encode(List.filled(32, 9));
    final server = await VPNService.importProfile('''[Interface]
Address = 10.77.0.6/32
PrivateKey = $k
[Peer]
PublicKey = $k
Endpoint = 192.0.2.1:51820
AllowedIPs = 0.0.0.0/0
# NEOS-SERVER: {"country":"Netherlands","code":"NL"}''');
    await tester.pumpWidget(const App());
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump(const Duration(seconds: 1));
    final bloc = tester
        .element(find.byKey(const Key('portal')))
        .read<VPNBloc>();
    bloc.add(VPNProfileImported(server));
    bloc.add(
      const VPNStatusUpdated({'status': 'connected', 'activeProtocol': 'wg'}),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Netherlands · NL'), findsOneWidget);
    expect(find.byKey(const ValueKey('flag-NL')), findsOneWidget);
    expect(find.text('WG · ЗАЩИЩЁНО'), findsOneWidget);
    bloc.add(
      const VPNStatusUpdated({'status': 'connected', 'activeProtocol': 'awg'}),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('WG · ЗАЩИЩЁНО'), findsNothing);
    expect(find.text('AWG · ЗАЩИЩЁНО'), findsOneWidget);
    bloc.add(const VPNStatusUpdated({'status': 'connected'}));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('AWG · ЗАЩИЩЁНО'), findsNothing);
    expect(find.text('ЗАЩИЩЁНО'), findsOneWidget);
    bloc.add(const VPNStatusUpdated({'status': 'disconnected'}));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('WG · НЕ ЗАЩИЩЁНО'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    // Build our app and trigger a frame.
    await tester.pumpWidget(const App());
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    // Verify that the app loads without errors.
    expect(find.byType(MaterialApp), findsOneWidget);
    // Let the start animations run without waiting for the looping portal.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('АКТИВИРОВАТЬ ЗАЩИТУ'), findsNothing);
    expect(find.text('ПРОФИЛИ'), findsNothing);
    Future<void> tap(Finder item) async {
      if (item.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          item,
          180,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await Scrollable.ensureVisible(tester.element(item), alignment: 0.5);
      await tester.pump();
      await tester.tap(item);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await tap(find.byKey(const Key('settings')));
    await tap(find.text('Веб-панель'));
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('Код привязки'), findsNothing);
    await tap(find.text(' Настройки'));
    await tap(find.text('Язык'));
    await tap(find.text('English'));
    expect(find.text('Done'), findsOneWidget);
    await tap(find.text('Interface colors'));
    await tap(find.text('Amber'));
    expect(palette, 3);
    await tap(find.text(' Settings'));
    await tap(find.text('VPN profiles'));
    await tap(find.byKey(const Key('reset-profiles')));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Reset НЕОСЬ?'), findsOneWidget);
    await tap(find.text('Cancel'));
    expect(palette, 3);
    expect(find.text('PROFILES'), findsNothing);
    await Scrollable.ensureVisible(
      tester.element(find.text('Scan QR code')),
      alignment: 0.5,
    );
    expect(find.text('Scan QR code'), findsOneWidget);
    await tap(find.text('Language'));
    await tap(find.text('Русский'));
    await tap(find.text('Готово'));
    await tester.tap(find.byKey(const Key('portal')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Настройки'), findsOneWidget);
    expect(find.text('Сканировать QR-код'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
