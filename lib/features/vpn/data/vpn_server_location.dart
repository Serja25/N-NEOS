import 'country_names.dart';

import 'dart:convert';

/// Optional display metadata only: it is never passed to the VPN engine.
class VpnServerLocation {
  const VpnServerLocation(this.country, this.code);

  final String country;
  final String code;

  static const field = 'neosServerLocation';
  static const _prefix = '# NEOS-SERVER: ';

  static VpnServerLocation? read(Object? value) {
    if (value is! Map) return null;
    final country = value['country'];
    final code = value['code'];
    final name = country is String ? country.trim() : '';
    final letters = code is String ? code.trim().toUpperCase() : '';
    final safeName =
        !['не указана', 'unknown', 'xx'].contains(name.toLowerCase()) &&
            name.length <= 60 &&
            !name.codeUnits.any((unit) => unit < 32 || unit == 127)
        ? name
        : '';
    const aliases = {
      'UK': 'GB',
      'США': 'US',
      'СОЕДИНЁННЫЕ ШТАТЫ': 'US',
      'АНГЛИЯ': 'GB',
      'ГОЛЛАНДИЯ': 'NL',
      'ОАЭ': 'AE',
      'РФ': 'RU',
      'USA': 'US',
    };
    final key = safeName.toUpperCase();
    final explicit = aliases[letters] ?? letters;
    final safeCode = countryNames.containsKey(explicit)
        ? explicit
        : aliases[key] ??
              countryNames.keys.firstWhere(
                (id) =>
                    id == key ||
                    countryNames[id]!.any((v) => v.toUpperCase() == key),
                orElse: () => '',
              );
    return safeName.isEmpty && safeCode.isEmpty
        ? null
        : VpnServerLocation(safeName, safeCode);
  }

  Map<String, String> get json => {'country': country, 'code': code};

  String get wgComment => '$_prefix${jsonEncode(json)}';

  static VpnServerLocation? fromWireGuard(String profile) {
    final lines = const LineSplitter()
        .convert(profile)
        .where((line) => line.startsWith(_prefix));
    if (lines.length != 1) return null;
    try {
      return read(jsonDecode(lines.single.substring(_prefix.length)));
    } on FormatException {
      return null;
    }
  }
}
