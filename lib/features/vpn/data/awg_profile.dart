import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Reads the compressed mobile QR produced by backend/provision/awg.mjs.
/// Only allow known WireGuard IPC fields, never arbitrary configuration lines.
class AwgProfile {
  static const prefix = 'NEOS-AWG-1:';
  static String standalone(Map<String, dynamic> client) {
    validate(client, client['hostName'] as String);
    return prefix + jsonEncode(client);
  }

  static Map<String, dynamic> readStandalone(String raw) {
    final client =
        jsonDecode(raw.substring(prefix.length)) as Map<String, dynamic>;
    return validate(client, client['hostName'] as String);
  }

  static Never invalid() =>
      throw const FormatException('Invalid NEOS AWG profile');
  static Map<String, dynamic> decode(String qr, String host) =>
      validate(_decodeQr(qr), host);

  static String standaloneFromQr(String qr) => standalone(_decodeQr(qr));

  static Map<String, dynamic> _decodeQr(String qr) {
    if (qr.length > 4096) {
      invalid();
    }
    final bytes = base64Url.decode(base64Url.normalize(qr.trim()));
    final header = ByteData.sublistView(bytes);
    if (bytes.length < 13 ||
        header.getUint16(0) != 1984 ||
        bytes[2] != 1 ||
        header.getUint32(4) != bytes.length - 8 ||
        header.getUint32(8) > 65536) {
      invalid();
    }
    final data = zlib.decode(bytes.sublist(12));
    if (data.length != header.getUint32(8)) {
      invalid();
    }
    final root = jsonDecode(utf8.decode(data));
    final item = root['containers'].single;
    final awg = item['awg'];
    if (item['container'] != 'amnezia-awg2' ||
        awg['protocol_version'] != '3.1') {
      invalid();
    }
    final client = jsonDecode(awg['last_config']);
    if (client is! Map<String, dynamic> ||
        client['hostName'] != root['hostName']) {
      invalid();
    }
    return client;
  }

  static Map<String, dynamic> validate(
    Map<String, dynamic> client,
    String host,
  ) {
    if (client['hostName'] != host ||
        InternetAddress.tryParse(host)?.type != InternetAddressType.IPv4) {
      invalid();
    }
    final port = client['port'];
    final ip = client['client_ip'];
    if (port is! int ||
        port < 1 ||
        port > 65535 ||
        ip is! String ||
        !ip.startsWith('10.8.1.') ||
        InternetAddress.tryParse(ip) == null) {
      invalid();
    }
    String key(String name) {
      final value = client[name];
      if (value is! String ||
          !RegExp(r'^[A-Za-z0-9+/]{43}=$').hasMatch(value) ||
          base64.decode(value).length != 32) {
        invalid();
      }
      return value;
    }

    final params = <String, String>{};
    for (final field in [
      'Jc',
      'Jmin',
      'Jmax',
      'S1',
      'S2',
      'S3',
      'S4',
      'H1',
      'H2',
      'H3',
      'H4',
      'RekeyAfterTime',
      'RekeyTimeout',
      'RejectAfterTime',
      'KeepaliveTimeout',
      'MaxHandshakeAttempts',
      'ContentPaddingAddition',
    ]) {
      if (field == 'ContentPaddingAddition' && client[field] == null) {
        continue;
      }
      final value = client[field].toString();
      if (!RegExp(r'^\d{1,10}(-\d{1,10})?$').hasMatch(value)) {
        invalid();
      }
      final bounds = value.split('-').map(int.parse);
      final limit = field.startsWith('H')
          ? 0xffffffff
          : field == 'Jc'
          ? 64
          : 1500;
      if (bounds.any((v) => v > limit) || bounds.first > bounds.last) {
        invalid();
      }
      final name = field
          .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}')
          .substring(1);
      params[name] = value;
    }
    for (final pair in {
      'RandomTrailers': 'random_trailers',
      'DisableCookies': 'disable_cookies',
    }.entries) {
      final v = client[pair.key];
      if (v != 'on' && v != 'off') {
        invalid();
      }
      params[pair.value] = v == 'on' ? 'true' : 'false';
    }
    for (var i = 1; i <= 5; i++) {
      final value = client['I$i'];
      if (value == null) {
        continue;
      }
      if (value is! String || !RegExp(r'^[ -~]{1,2048}$').hasMatch(value)) {
        invalid();
      }
      params['i$i'] = value;
    }
    params['header_protection_key'] = base64
        .decode(key('HeaderProtectionKey'))
        .map((v) => v.toRadixString(16).padLeft(2, '0'))
        .join();
    return {
      'endpoint': '$host:$port',
      'address': ['$ip/32'],
      'allowedIps': ['0.0.0.0/0', '::/0'],
      'dns': ['1.1.1.1', '1.0.0.1'],
      'mtu': 1280,
      'keepalive': 25,
      'serverPublicKey': key('server_pub_key'),
      'privateKey': key('client_priv_key'),
      'presharedKey': key('psk_key'),
      'parameters': params,
    };
  }
}
