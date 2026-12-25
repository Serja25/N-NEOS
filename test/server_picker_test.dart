import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/features/vpn/data/phone_profiles.dart';
import 'package:neos/features/vpn/presentation/screens/server_picker.dart';
import 'package:neos/features/vpn/data/vpn_service.dart';

void main() {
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
                    builder: (_) => ServerPicker(phone),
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
      expect(find.text('🇳🇱'), findsOneWidget);
      expect(find.text('WG · example.org:28761'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      await tester.tap(find.text('WG · example.org:28761'));
      await tester.pumpAndSettle();
      expect(result, config);
      await open();
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect((result as RevokeProfile).profile['id'], 'one');
      expect(phone.profiles, hasLength(1));
    },
  );
}
