import 'package:flutter_svg/flutter_svg.dart';
import 'package:neos/features/vpn/data/country_names.dart';
import 'package:neos/features/vpn/data/vpn_server_location.dart';

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/features/vpn/data/phone_profiles.dart';
import 'package:neos/features/vpn/presentation/screens/server_picker.dart';
import 'package:neos/features/vpn/data/vpn_service.dart';

void main() {
  test('Every bundled flag decodes offline', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(countryNames.length, greaterThanOrEqualTo(249));
    for (final code in countryNames.keys) {
      final info = await vg.loadPicture(
        SvgAssetLoader('assets/flags/$code.svg'),
        null,
      );
      expect(info.size.width, greaterThan(0), reason: code);
      info.picture.dispose();
    }
    expect(
      VpnServerLocation.read({'country': 'Германия', 'code': 'XX'})?.code,
      'DE',
    );
    expect(
      VpnServerLocation.read({'country': 'Не указана', 'code': 'XX'}),
      isNull,
    );
  });
  testWidgets('Remove a legacy QR even without panel and do not resurrect it', (
    tester,
  ) async {
    final key = base64Encode(List.filled(32, 3));
    final qr =
        '[Interface]\nPrivateKey = $key\nAddress = 10.77.0.2/32\n[Peer]\nPublicKey = $key\nEndpoint = example.org:51820\nAllowedIPs = 0.0.0.0/0';
    FlutterSecureStorage.setMockInitialValues({});
    await VPNService.importProfile(qr);
    Object? action;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                action = await showModalBottomSheet<Object>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => ServerPicker(
                    PhoneProfiles(),
                    onRemove: (request, report) async {
                      action = request;
                      await VPNService.forgetRevoked(
                        (request as RemoveLocal).profile,
                      );
                      report("Removed");
                    },
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(action, isA<RemoveLocal>());
    expect(find.byType(ServerPicker), findsOneWidget);
    expect(find.text('Removed'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(await VPNService.selectedProfile(), isNull);
    expect(await VPNService.savedQr(), isNull);
    await VPNService.importProfile(qr, fromPanel: true);
    await VPNService.importProfile(qr, fromPanel: true);
    expect(await VPNService.savedQr(), isNull);
  });

  testWidgets(
    'phone menu shows flag, endpoint and returns only the target profile',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = base64Encode(List.filled(32, 3));
      FlutterSecureStorage.setMockInitialValues({
        'neos_phone_v1': jsonEncode({
          'profiles': [
            {
              'id': 'one',
              'pub': 'k',
              'name': 'Amsterdam',
              'address': '10.77.0.2',
              'endpoint': 'example.org:28761',
              'server_key': key,
              'server_country': 'Netherlands',
              'server_country_code': 'nl',
            },
          ],
          'keys': {'k': base64Encode(List.filled(32, 4))},
        }),
      });
      final phone = PhoneProfiles();
      await phone.loadCached();
      final config = phone.configuration(phone.profiles.single);
      await VPNService.importProfile(config, fromPanel: true);
      Object? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet<Object>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ServerPicker(
                      phone,
                      onRemove: (request, report) async {
                        result = request;
                      },
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.byKey(const ValueKey('flag-NL')), findsOneWidget);
      expect(find.text('WG · example.org:28761'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('flag-NL')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'германия');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('country-DE')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('flag-DE')), findsOneWidget);
      final cached = PhoneProfiles();
      await cached.loadCached();
      expect(cached.overrideFor('example.org:5858'), 'DE');
      await tester.tap(find.text('WG · example.org:28761'));
      await tester.pumpAndSettle();
      expect(result, config);
      await open();
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.byType(ServerPicker), findsOneWidget);
      expect((result as RevokeProfile).profile['id'], 'one');
      expect(phone.profiles, hasLength(1));
    },
  );
}
