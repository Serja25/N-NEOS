import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/data/phone_profiles.dart';
import 'package:neos/features/vpn/data/vpn_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Revoking one route keeps a key still used by a second route', () async {
    FlutterSecureStorage.setMockInitialValues({
      'neos_phone_v1': jsonEncode({
        'token': 'test',
        'profiles': [
          {'id': 'p1', 'pub': 'one'},
          {'id': 'p2', 'pub': 'one'},
        ],
        'keys': {'one': 'shared'},
      }),
    });
    final api = Dio(BaseOptions(baseUrl: 'https://example.invalid/'));
    api.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) => handler.resolve(
          Response(
            requestOptions: request,
            statusCode: 200,
            data: {
              'data': {'revoked': true},
            },
          ),
        ),
      ),
    );
    final inbox = PhoneProfiles(api: api);
    await inbox.loadCached();
    await inbox.revoke('p1');
    final storage = const FlutterSecureStorage();
    expect(jsonDecode((await storage.read(key: 'neos_phone_v1'))!)['keys'], {
      'one': 'shared',
    });
    await inbox.revoke('p2');
    expect(
      jsonDecode((await storage.read(key: 'neos_phone_v1'))!)['keys'],
      isEmpty,
    );
    inbox.dispose();
  });
  test('sync discards keys only for explicitly withdrawn profiles', () async {
    FlutterSecureStorage.setMockInitialValues({
      'neos_phone_v1': jsonEncode({
        'token': 'test',
        'profiles': [
          {'id': 'p1', 'pub': 'one'},
          {'id': 'p2', 'pub': 'two'},
        ],
        'keys': {'one': 's', 'two': 't', 'spare': 'u'},
      }),
    });
    final api = Dio(
      BaseOptions(baseUrl: 'https://example.invalid/api/v1/phones/'),
    );
    api.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) => handler.resolve(
          Response(
            requestOptions: request,
            statusCode: 200,
            data: {
              'data': {
                'profiles': [],
                'withdrawn': ['p1'],
              },
            },
          ),
        ),
      ),
    );
    final phone = PhoneProfiles(api: api);
    await phone.sync();
    final saved = jsonDecode(
      (await const FlutterSecureStorage().read(key: 'neos_phone_v1'))!,
    );
    expect(saved['keys'], {'two': 't', 'spare': 'u'});
    expect(saved['profiles'], isEmpty);
  });
  test(
    'accepted deferred revocation removes only the requested profile',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'neos_phone_v1': jsonEncode({
          'token': 'test',
          'profiles': [
            {'id': 'p1', 'pub': 'one'},
            {'id': 'p2', 'pub': 'two'},
          ],
          'keys': {'one': 's', 'two': 't'},
        }),
      });
      final api = Dio(
        BaseOptions(baseUrl: 'https://example.invalid/api/v1/phones/'),
      );
      api.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) => handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 202,
              data: {
                'data': {'queued': true, 'revoked': false},
              },
            ),
          ),
        ),
      );
      final phone = PhoneProfiles(api: api);
      await phone.loadCached();
      expect(await phone.revoke('p1'), isTrue);
      final reopened = PhoneProfiles(api: api);
      await reopened.loadCached();
      expect(reopened.profiles.single['id'], 'p2');
      final saved = jsonDecode(
        (await const FlutterSecureStorage().read(key: 'neos_phone_v1'))!,
      );
      expect(saved['keys'], {'two': 't'});
    },
  );
  test(
    'Revocation reports a node failure separately from an offline phone',
    () {
      final req = RequestOptions(path: 'profiles/example');
      final offline = DioException(requestOptions: req);
      final node = DioException(
        requestOptions: req,
        response: Response(
          requestOptions: req,
          statusCode: 502,
          data: 'sensitive backend details',
        ),
      );
      expect(PhoneProfiles.revokeError(node), contains('VPN-сервере'));
      expect(PhoneProfiles.revokeError(node), isNot(contains('sensitive')));
      expect(
        PhoneProfiles.revokeError(offline),
        isNot(PhoneProfiles.revokeError(node)),
      );
    },
  );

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
