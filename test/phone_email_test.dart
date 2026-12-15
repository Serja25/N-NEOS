import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/features/vpn/data/phone_profiles.dart';
import 'package:neos/features/vpn/presentation/screens/phone_profiles_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = base64Encode(List.filled(32, 7));
  final receipt = 'r' * 43;
  final config =
      '[Interface]\nPrivateKey = $key\nAddress = 10.77.0.4/32\n'
      '[Peer]\nPublicKey = $key\nEndpoint = example.org:51820\n'
      'AllowedIPs = 0.0.0.0/0\nPersistentKeepalive = 25';
  final qr = '$config\n# NEOS-QR: $receipt';
  late Dio api;
  late List<RequestOptions> requests;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    requests = [];
    api = Dio(BaseOptions(baseUrl: 'https://example.invalid/api/v1/phones/'));
    api.interceptors.add(
      InterceptorsWrapper(
        onRequest: (req, next) {
          requests.add(req);
          next.resolve(
            Response(
              requestOptions: req,
              statusCode: 200,
              data: {
                'data': {
                  'label': 'iPhone · ABCD0001',
                  'device': 'ABCD0001',
                  if (req.path == 'profiles') 'profiles': [],
                },
              },
            ),
          );
        },
      ),
    );
  });

  test('validate a complete email and a single well-formed QR receipt', () {
    for (final value in [
      '',
      'a@',
      'a@b',
      'a@@b.net',
      'a@-b.c',
      '..a@b.c',
      'a @b.c',
    ]) {
      expect(PhoneProfiles.validateEmail(value), isNotNull);
    }
    expect(PhoneProfiles.validateEmail('  one+test@example.org '), isNull);
    expect(PhoneProfiles.qrReceipt(config), isNull);
    expect(PhoneProfiles.qrReceipt(qr.replaceAll('\n', '\r\n')), receipt);
    expect(
      () => PhoneProfiles.qrReceipt('$qr\n# NEOS-QR: $receipt'),
      throwsFormatException,
    );
    expect(
      () => PhoneProfiles.qrReceipt('$config\n# NEOS-QR: x'),
      throwsFormatException,
    );
    expect(
      () => PhoneProfiles.qrReceipt(qr.replaceAll('51820', '65536')),
      throwsFormatException,
    );
  });

  test(
    'email creates a contact and reopening keeps the same device for QR',
    () async {
      final app = PhoneProfiles(api: api);
      expect(await app.enroll(address: 'wrong'), isFalse);
      expect(requests, isEmpty);
      expect(
        await app.enroll(address: '  Name@Example.org  '),
        isTrue,
        reason: app.message,
      );
      final token = requests.single.headers['Authorization'];
      final body = requests.single.data as Map;
      expect(
        body.keys,
        unorderedEquals(['email', 'publicKeys', 'origin', 'platform']),
      );
      expect(body['origin'], 'email');
      expect(body['email'], 'name@example.org');
      expect((body['publicKeys'] as List).toSet(), hasLength(8));
      expect(app.deviceId, 'ABCD0001');
      final opened = PhoneProfiles(api: api);
      await opened.sync();
      expect(opened.email, 'name@example.org');
      expect(await opened.enroll(qrProfile: qr), isTrue);
      expect(requests.last.headers['Authorization'], token);
      final scan = requests.last.data as Map;
      expect(scan.keys, unorderedEquals(['origin', 'platform', 'claim']));
      expect(scan['claim'], receipt);
      expect(scan['origin'], 'qr');
      expect(jsonEncode(scan).contains(key), isFalse);
    },
  );

  test('scanning requires an email before posting and leaves private key on device', () async {
    final app = PhoneProfiles(api: api);
    expect(await app.enroll(qrProfile: qr), isFalse);
    expect(requests, isEmpty);
    expect(await app.enroll(address: 'new@example.org', qrProfile: qr), isTrue);
    final body = requests.single.data as Map;
    expect(
      body.keys,
      unorderedEquals(['email', 'origin', 'publicKeys', 'claim', 'platform']),
    );
    expect(body['claim'], receipt);
    expect(jsonEncode(body).contains(key), isFalse);
    expect(app.email, 'new@example.org');
    expect(app.paired, isTrue);
  });

  test('network failure and retry reuse a single registration', () async {
    final app = PhoneProfiles(api: api);
    RequestOptions? failed;
    api.interceptors.insert(
      0,
      InterceptorsWrapper(
        onRequest: (request, handler) {
          if (failed != null) return handler.next(request);
          failed = request;
          handler.reject(DioException(requestOptions: request));
        },
      ),
    );
    expect(
      await app.enroll(address: 'retry@example.org', qrProfile: qr),
      isFalse,
    );
    expect(app.paired, isFalse);
    expect(
      await app.enroll(address: 'retry@example.org', qrProfile: qr),
      isTrue,
    );
    expect(
      failed!.headers['Authorization'],
      requests.single.headers['Authorization'],
    );
    expect(failed!.data['publicKeys'], requests.single.data['publicKeys']);
  });

  testWidgets(
    'QR confirmation, privacy notice, invalid input and back without submission',
    (tester) async {
      final app = PhoneProfiles(api: api);
      await tester.pumpWidget(
        MaterialApp(
          home: PhoneProfilesScreen(inbox: app, qrProfile: qr),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('QR-код считан'), findsOneWidget);
      expect(find.textContaining('GPS'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'x');
      await tester.tap(find.text('Сохранить профиль'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Введите адрес целиком'), findsOneWidget);
      expect(requests, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(app.paired, isFalse);
    },
  );
}
