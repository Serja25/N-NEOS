import 'package:material_ui/material_ui.dart';
import 'package:neos/features/vpn/presentation/screens/protocol_settings.dart';
import 'package:neos/features/vpn/data/vpn_server_location.dart';
import 'package:neos/features/vpn/presentation/screens/wireguard_qr_scanner_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:neos/features/vpn/data/vpn_service.dart';

import 'dart:convert';
import 'dart:io';

import 'package:neos/features/vpn/data/phone_profiles.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/data/awg_profile.dart';

void main() {
  // From backend/provision/awg.mjs using dummy keys filled with 0x01.
  const qr =
      'B8ABAAAAA3gAAAkQeNqlVttu4zYQ_RVhnilHF3uTEvCDmw3qJOjWrQ30IQwMRqIT1jIlkLQTN8hn9LEL7Hs_xp9UzOiS1e4WaLwwDB2dmeGQnOGhniErjZfaKOuA3zy_vgIHuTHqTy1D-XifAAP5eA_8Ga4y4O8YXG20AR5HiOQT8FHEYB4DjxMG86R5ps1zWD-naGcwTYDjWwo8ZTAdAh8ymCqZKzuzpVeZ16W5VnvgMPn14sf_-R8Dg9_UWu0nK6_sQm8UcIijKIyTqDUhW249cEjDUyL_UJnvBYyiMD7DgGulKlnonXoNGoXxCBj8LJ-m0uTuQa7VxHu1qbyj0LDOJE1ebhZW6oJ2FUoDDN5rJ-8KdV6Wa606tiotDXw2OgMG3krjkFpWtvQlcNjmFTDQbvGgbT6T1u_PS7PS98C93SoG5JeVxXKnrNOlwZUNYmBQSOeXWeMLzwIeSuc_yI0SwAXEPySDaJAMYgFM0CQEcJwEE5AVWhmcgd4t12pP_m8pAw3ZDrK9--4xdFVPORqcDeJB-pnpMj9uYKfsTtnvm1zl1scH58bF9aIG9GvJpCGjQdSQriq0X2yNUcViX2Hxoj471145AfzmlgmQRVE-qnypK6IERDRUdBLRYJwjQMcKu8V53N61UtWS-pySJ6MwHZG3dr_crbYuk3gaLww2L-439Z2Aq0ygDAjSAUFCIEgJBEmBgDmuME4QJR1KOzRs0ZT8EKAbMeiVIkCnIYKvteG4je_rQ9NXpBCv5ua4kzENTxtDTyfqwFopyP6lVpADqgVZv6UXzRBhm7mnGWQsDVn6uvG5pT7dxNxcGq_sSmbqVggzyXOrnAvGQXtoTtJECPP-wxy5uudY0PaZMDOrd9Kra7UPxsGbNlWYqywYB-8QbLShlITlUzAORojnMbKYf550KO3QsEVT8kOAbsSgV4oAnYYIvm6Et8-43wQ05boFGlNTQ8wdnhLZKz4GNKUX5svC46Kx7MJ8q-gUGtaZegUPxkFpsEK9YresEOZmppTF2s62d4XOjlr3zCr3IK3Kj4qe1NpyOcNpdbrCAhIVYS5MXpXa4AZ0lwvdKJi4U5tuu7DCpDTCCHiBl5dbBrlayW3hz__7C6S9w_CybZMABrrM6srX99_h78Nfh4-HT4d_gsnvPwUn3SFAT-NiDK6PQE0kRNBRgJd_AXNBugU';
  test('One scanner recognizes plain WG and standalone mobile AWG', () {
    final k = base64.encode(List.filled(32, 7));
    final wg =
        '''[Interface]
Address = 10.77.0.6/32
PrivateKey = $k
[Peer]
PublicKey = $k
Endpoint = 192.0.2.1:51820
AllowedIPs = 0.0.0.0/0''';
    expect(parseVpnQrProfile(wg), (raw: wg, profile: wg, awg: false));
    final parsed = parseVpnQrProfile(qr);
    expect(parsed.awg, isTrue);
    expect(parsed.raw, qr);
    expect(
      AwgProfile.readStandalone(parsed.profile)['endpoint'],
      '192.0.2.1:5858',
    );
    expect(parseVpnQrProfile(parsed.profile).awg, isTrue);
    expect(() => parseVpnQrProfile('not a VPN QR'), throwsFormatException);
  });
  test('VPN import preserves server-supplied country for WG and AWG', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    final loc = VpnServerLocation.read({
      'country': 'Netherlands',
      'code': 'nl',
    })!;
    expect(
      PhoneProfiles.profileLocation({
        'server_country': 'Netherlands',
        'server_country_code': 'NL',
      })?.code,
      'NL',
    );
    final k = base64.encode(List.filled(32, 7));
    final wg =
        '''[Interface]
Address = 10.77.0.6/32
PrivateKey = $k
[Peer]
PublicKey = $k
Endpoint = 192.0.2.1:51820
AllowedIPs = 0.0.0.0/0''';
    final imported = await VPNService.importProfile('$wg\n${loc.wgComment}');
    expect(imported.country, 'NL');
    expect((await VPNService.getSavedServer())?.countryName, 'Netherlands');
    expect(
      VpnServerLocation.fromWireGuard('$wg\n# NEOS-SERVER: invalid'),
      isNull,
    );
    final raw = AwgProfile.standaloneFromQr(qr);
    final client = jsonDecode(
      raw.substring(AwgProfile.prefix.length),
    ) as Map<String, dynamic>;
    final awg = AwgProfile.standalone({
      ...client,
      VpnServerLocation.field: loc.json,
    });
    expect((await VPNService.importProfile(awg)).country, 'NL');
    expect((await VPNService.getSavedServer())?.countryName, 'Netherlands');
    expect((await VPNService.importProfile(wg)).country, isEmpty);
  });
  test('Decode NEOS mobile AmneziaWG 3.1 QR', () {
    final data = AwgProfile.decode(qr, '192.0.2.1');
    expect(data['endpoint'], '192.0.2.1:5858');
    expect(data['parameters']['header_protection_key'], '01' * 32);
    expect(data['parameters']['random_trailers'], 'true');
    expect(data['parameters']['rekey_after_time'], '100-120');
    expect(data['parameters']['jc'], '6');
  });
  test('Open Node delivery only with matching phone key', () async {
    // Test-only X25519 pair and synthetic AWG data.
    final fixture = jsonDecode(
      '{"secret":"8Dk3+HFo2z4o1NjNK0GsDQ83IDg+O0m+19fP1jozlXY=","profile":{"id":"fixture","awg_box":"P+pKjISmsrB28XC1SIXWD0xSrTySXw5ioutX7A9uCzn6XWHjSujN+lQdA6NAP47UwdgzWFCFzTBBJiye4NNoql+PDzXwF663156LC8e86xg/YliOd9M+LXc/yRJpA49CgwOGw1s+jkUDkgqeWBRnQ0PHqgqXP8QvKlBoqaoKcJJT04VRPCTPNPrgqC+/TkHQaMS61ZeyA/zjvSDJxLqdyDmv9BS+JyFZHkmXw8sbI/rudqT+/25eDCWSH55Air2aHn5Ohw3qT/59NzBx9qGNWngFl22+AgcvrZlnpZahjnjHjgpOaF1jiHR8f2+ebA1/lhvpMbflWiaU8v0EL2ToildblauVPPoJLxj83k3IV6znJBpewqaGxSIRcWuQbuImPo9I57ILiVbxIzlWHMwBvXzRUarYl1pMJTJi3/PN59DGUUOcCtXtzymbdeqgv22alYdn7wv5QgJS+44ejD1u2TAnXwqqlOpP30t5YL0TkxOVearJk/tRVSF08lDktQgpeo/K6clu+TQjGu7rU/J4NcIPhrDTm+Bb3K9ROKDPFyNFaBPgf56sq9om0TNUIspeo6w+yp7tI2dT8HMr6YvjA4s3kcEWPITcxiWClXLDtUG6XIn/VqTjb9kKISrlaf5GX+vdtB51jkCdpdGaOgNzDOQea0LWY3U2aAMhE20etBuIgOOdPp3RY8w4HFQa3qmv8eXYNQM6kdPE+KLsqxXxvENTvapF+mCLJzwcdAaqa/j+ZMSz9TmMSSCazeRZyiXoRQKTYiQo3ZwE8NHX1pUfqjM4FhzVvUN7WE5bAQkMmO3jW+cxdi500Cyog858aLcKXTEYALSSj6VNy59gmeun2BBjIS7EYW3ZeS6m/m73fG6+dBjarD7JUac0m/cavEU8NMbKd+hNIU/Ansf5hhYOUCCJVi8NLNWc4LYeS/kJsv/xISXPD96Yio7+B3GOgdP0yWDYapb1uqwJBrnhdVubn+mfbYV6hDzgtXkp6vW8TWcP1vLucx0oilOmIrZtR/v8WtKpHSomyRgTD2wfqOnxVGRR2fu0XCWiTCXw3Caju2wopfq0nPtDcv/UuLO6b4B71AXEQQZ3+S8C62MugHZYWefG0x563nYhNF1M5um5acHh7i2QIuquvazDk/dnTTvXBvs=","endpoint":"192.0.2.1:5858","address":"10.8.1.3","server_key":"AQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQE="}}',
    );
    final p = fixture['profile'] as Map<String, dynamic>;
    final client = await PhoneProfiles.openAwg(p, fixture['secret']);
    expect(client['port'], 5858);
    await expectLater(
      PhoneProfiles.openAwg(p, base64Encode(List.filled(32, 42))),
      throwsA(anything),
    );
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
  test('Standalone AWG keeps its identity and resolves only local WG on the same host', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final awg = AwgProfile.standaloneFromQr(qr);
    final key = base64.encode(List.filled(32, 7));
    final entries = {
      'neos_wireguard_profile_v1': awg,
      'neos_phone_v1': jsonEncode({
        'keys': {'a': key, 'b': key},
        'profiles': [
          for (final host in ['192.0.2.1', '192.0.2.2'])
            {
              'pub': host.endsWith('1') ? 'a' : 'b',
              'address': '10.77.0.4',
              'endpoint': '$host:51820',
              'server_key': key,
            },
        ],
      }),
    };
    FlutterSecureStorage.setMockInitialValues(entries);
    final initial = await VPNService.standaloneOptions();
    expect(initial.mode, 'awg');
    expect(initial.labels.length, 1);
    expect(
      (await VPNService.standaloneArguments(awg))['endpoint'],
      '192.0.2.1:5858',
    );
    await VPNService.setStandaloneMode('wg', initial.selected);
    final wg = await VPNService.standaloneArguments(awg);
    expect(wg['endpoint'], '192.0.2.1:51820');
    expect(wg.containsKey('neosAwg'), isFalse);
    await VPNService.setStandaloneMode('auto', initial.selected);
    final auto = await VPNService.standaloneArguments(awg);
    expect(auto['neosMode'], 'auto');
    expect(auto['neosAwg']['endpoint'], '192.0.2.1:5858');
    await VPNService.setStandaloneMode('awg', null);
    expect((await VPNService.standaloneOptions()).mode, 'awg');
    await const FlutterSecureStorage().delete(key: 'neos_phone_v1');
    expect((await VPNService.standaloneOptions()).labels, isEmpty);
    await expectLater(
      VPNService.setStandaloneMode('wg', initial.selected),
      throwsFormatException,
    );
  });
  testWidgets('Standalone AWG still shows all protocol choices', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'neos_wireguard_profile_v1': AwgProfile.standaloneFromQr(qr),
    });
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ProtocolSettings())),
    );
    await tester.pumpAndSettle();
    final selector = tester.widget<SegmentedButton<String>>(
      find.byType(SegmentedButton<String>),
    );
    expect(selector.selected, {'awg'});
    expect(selector.segments.map((e) => e.value), ['auto', 'wg', 'awg']);
    expect(selector.segments.map((e) => e.enabled), [false, false, true]);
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
