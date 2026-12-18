import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';
import 'package:neos/features/vpn/data/phone_profiles.dart';
import 'package:neos/features/vpn/presentation/screens/apple_settings.dart';

class _PanelInbox extends PhoneProfiles {
  String _address = '';
  final submissions = <String>[];

  @override
  bool get paired => _address.isNotEmpty;

  @override
  String get email => _address;

  @override
  Future<bool> enroll({String? address, String? qrProfile}) async {
    expect(qrProfile, isNull);
    submissions.add(address!);
    _address = address.trim().toLowerCase();
    notifyListeners();
    return true;
  }
}

void main() {
  testWidgets('Web panel pairs by email and shows the linked address', (
    tester,
  ) async {
    final oldLanguage = english;
    english = true;
    addTearDown(() => english = oldLanguage);
    final inbox = _PanelInbox();
    addTearDown(inbox.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: AppleSettings(inbox: inbox, onProfiles: () {}, onScan: () {}),
      ),
    );
    await tester.tap(find.text('Web panel'));
    await tester.pumpAndSettle();

    final field = find.byType(TextFormField);
    expect(field, findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Pairing code'), findsNothing);
    final pair = find.widgetWithText(FilledButton, 'Pair');
    await tester.ensureVisible(pair);
    await tester.tap(pair);
    await tester.pumpAndSettle();
    expect(inbox.submissions, isEmpty);
    expect(field, findsOneWidget);

    await tester.enterText(field, ' Name@Example.org ');
    await tester.ensureVisible(pair);
    await tester.tap(pair);
    await tester.pumpAndSettle();

    expect(inbox.submissions, [' Name@Example.org ']);
    expect(find.text('App linked'), findsOneWidget);
    expect(find.text('name@example.org'), findsOneWidget);
    expect(field, findsNothing);
  });
}
