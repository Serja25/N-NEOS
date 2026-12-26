import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/data/phone_profiles.dart';
import 'package:neos/features/vpn/data/vpn_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('QR preview only shows the protocol and endpoint', () {
    const profile =
        '[Interface]\nPrivateKey = hidden\n[Peer]\nEndpoint = example.org:51820';
    expect(VPNService.profileLabel(profile), 'WG · example.org:51820');
    expect(
      VPNService.profileLabel('Endpoint = [::1]:28761'),
      'WG · [::1]:28761',
    );
    expect(VPNService.profileLabel('Endpoint = hidden@host:80'), isNull);
    expect(VPNService.profileLabel('Endpoint = host:65536'), isNull);
    expect(VPNService.profileLabel(''), isNull);
  });
  test(
    'pair once, fetch on reopening and keep the original QR profile',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = Dio(
        BaseOptions(baseUrl: 'https://example.invalid/api/v1/phones/'),
      );
      final requests = <String>[];
      final publicKeys = <String>[];
      var token = '';
      var active = true;
      final serverKey = base64Encode(List.filled(32, 12));
      api.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            requests.add(request.path);
            dynamic data;
            if (request.path == 'pair') {
              final body = request.data as Map;
              expect(
                body.keys,
                unorderedEquals(['code', 'token', 'publicKeys']),
              );
              expect(body['code'], 'ABCD12345678');
              publicKeys.addAll(List<String>.from(body['publicKeys']));
              expect(publicKeys.toSet(), hasLength(8));
              token = body['token'];
              expect(token, hasLength(43));
              data = {'label': 'my phone'};
            } else {
              expect(request.headers['Authorization'], 'Bearer $token');
              if (request.path == 'profiles/p1') {
                expect(request.method, 'DELETE');
                data = {'revoked': !active};
              } else if (request.path == 'received') {
                expect(request.data['ids'], ['p1']);
                data = true;
              } else {
                data = {
                  'available': 13,
                  'profiles': [
                    if (active)
                      {
                        'id': 'p1',
                        'pub': publicKeys.first,
                        'name': 'test',
                        'server': 'node',
                        'server_key': serverKey,
                        'endpoint': 'example.com:51820',
                        'address': '10.77.0.7',
                      },
                  ],
                };
              }
            }
            handler.resolve(
              Response(
                requestOptions: request,
                data: {'data': data},
                statusCode: 200,
              ),
            );
          },
        ),
      );
      final phone = PhoneProfiles(api: api);
      await phone.sync();
      await phone.sync(code: 'abc');
      expect(requests, isEmpty);
      await phone.sync(code: 'abcd 1234 5678');
      expect(requests, ['pair', 'profiles', 'received']);
      final config = phone.configuration(phone.profiles.single);
      final private = base64Decode(
        config.split('PrivateKey = ')[1].split('\n').first,
      );
      final pair = await X25519().newKeyPairFromSeed(private);
      expect(
        base64Encode((await pair.extractPublicKey()).bytes),
        publicKeys.first,
      );
      final original = config.replaceFirst('example.com', 'original.example');
      await VPNService.importProfile(original);
      final reopened = PhoneProfiles(api: api);
      await reopened.sync();
      expect(reopened.profiles, hasLength(1));
      expect(
        (await VPNService.getSavedServer())?.endpoint,
        'original.example:51820',
      );
      await VPNService.importProfile(config, fromPanel: true);
      expect(await VPNService.savedQr(), original);
      await expectLater(reopened.revoke('p1'), throwsFormatException);
      expect(reopened.profiles, hasLength(1));
      active = false;
      await reopened.revoke('p1');
      expect(reopened.profiles, isEmpty);
      expect(await VPNService.forgetRevoked(config), isTrue);
      expect(await VPNService.getSavedServer(), isNull);
      expect(await VPNService.savedQr(), original);
      await reopened.sync();
      expect(reopened.profiles, isEmpty);
      expect(requests.where((e) => e == 'pair'), hasLength(1));
    },
  );
}
