import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:neos/features/vpn/data/vpn_service.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/data/awg_profile.dart';

void main() {
  // From backend/provision/awg.mjs using dummy keys filled with 0x01.
  const qr =
      'B8ABAAAAA3gAAAkQeNqlVttu4zYQ_RVhnilHF3uTEvCDmw3qJOjWrQ30IQwMRqIT1jIlkLQTN8hn9LEL7Hs_xp9UzOiS1e4WaLwwDB2dmeGQnOGhniErjZfaKOuA3zy_vgIHuTHqTy1D-XifAAP5eA_8Ga4y4O8YXG20AR5HiOQT8FHEYB4DjxMG86R5ps1zWD-naGcwTYDjWwo8ZTAdAh8ymCqZKzuzpVeZ16W5VnvgMPn14sf_-R8Dg9_UWu0nK6_sQm8UcIijKIyTqDUhW249cEjDUyL_UJnvBYyiMD7DgGulKlnonXoNGoXxCBj8LJ-m0uTuQa7VxHu1qbyj0LDOJE1ebhZW6oJ2FUoDDN5rJ-8KdV6Wa606tiotDXw2OgMG3krjkFpWtvQlcNjmFTDQbvGgbT6T1u_PS7PS98C93SoG5JeVxXKnrNOlwZUNYmBQSOeXWeMLzwIeSuc_yI0SwAXEPySDaJAMYgFM0CQEcJwEE5AVWhmcgd4t12pP_m8pAw3ZDrK9--4xdFVPORqcDeJB-pnpMj9uYKfsTtnvm1zl1scH58bF9aIG9GvJpCGjQdSQriq0X2yNUcViX2Hxoj471145AfzmlgmQRVE-qnypK6IERDRUdBLRYJwjQMcKu8V53N61UtWS-pySJ6MwHZG3dr_crbYuk3gaLww2L-439Z2Aq0ygDAjSAUFCIEgJBEmBgDmuME4QJR1KOzRs0ZT8EKAbMeiVIkCnIYKvteG4je_rQ9NXpBCv5ua4kzENTxtDTyfqwFopyP6lVpADqgVZv6UXzRBhm7mnGWQsDVn6uvG5pT7dxNxcGq_sSmbqVggzyXOrnAvGQXtoTtJECPP-wxy5uudY0PaZMDOrd9Kra7UPxsGbNlWYqywYB-8QbLShlITlUzAORojnMbKYf550KO3QsEVT8kOAbsSgV4oAnYYIvm6Et8-43wQ05boFGlNTQ8wdnhLZKz4GNKUX5svC46Kx7MJ8q-gUGtaZegUPxkFpsEK9YresEOZmppTF2s62d4XOjlr3zCr3IK3Kj4qe1NpyOcNpdbrCAhIVYS5MXpXa4AZ0lwvdKJi4U5tuu7DCpDTCCHiBl5dbBrlayW3hz__7C6S9w_CybZMABrrM6srX99_h78Nfh4-HT4d_gsnvPwUn3SFAT-NiDK6PQE0kRNBRgJd_AXNBugU';
  test('Decode NEOS mobile AmneziaWG 3.1 QR', () {
    final data = AwgProfile.decode(qr, '192.0.2.1');
    expect(data['endpoint'], '192.0.2.1:5858');
    expect(data['parameters']['header_protection_key'], '01' * 32);
    expect(data['parameters']['random_trailers'], 'true');
    expect(data['parameters']['rekey_after_time'], '100-120');
    expect(data['parameters']['jc'], '6');
  });
  test('Standalone AWG without WG or QR pairing', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    final root = jsonDecode(
      utf8.decode(
        zlib.decode(base64Url.decode(base64Url.normalize(qr)).sublist(12)),
      ),
    );
    final client = jsonDecode(root['containers'].single['awg']['last_config']);
    final profile = AwgProfile.standalone(client);
    await VPNService.importProfile(profile, fromPanel: true);
    expect(await VPNService.protocolMode(), 'standalone');
    expect((await VPNService.getSavedServer())?.endpoint, '192.0.2.1:5858');
    expect(await VPNService.savedQr(), isNull);
  });
  test('Reject another VPS and malformed QR', () {
    expect(() => AwgProfile.decode(qr, '192.0.2.2'), throwsFormatException);
    expect(
      () => AwgProfile.decode(qr.substring(0, 40), '192.0.2.1'),
      throwsFormatException,
    );
  });
  test(
    'Link only the matching WireGuard identity and preserve it on unlink',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues({});
      String primary(int seed) =>
          '''[Interface]
Address = 10.77.0.6/32
PrivateKey = ${base64.encode(List.filled(32, seed))}
DNS = 1.1.1.1
[Peer]
PublicKey = ${base64.encode(List.filled(32, 4))}
Endpoint = 192.0.2.1:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25''';
      await VPNService.importProfile(primary(2));
      await VPNService.setProtocol('auto', qr: qr);
      expect(await VPNService.protocolMode(), 'auto');
      await VPNService.setProtocol('awg');
      expect(await VPNService.protocolMode(), 'awg');
      await VPNService.importProfile(primary(3));
      expect(await VPNService.protocolMode(), 'unpaired');
      await VPNService.importProfile(primary(2));
      expect(await VPNService.protocolMode(), 'awg');
      await VPNService.setProtocol('remove');
      expect(await VPNService.protocolMode(), 'unpaired');
      expect(await VPNService.savedQr(), primary(2));
    },
  );
}
