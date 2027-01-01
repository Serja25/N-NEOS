import 'country_names.dart';
import 'vpn_server_location.dart';

import 'package:path_provider/path_provider.dart';

import 'package:neos/core/appearance.dart';

import 'dart:convert';
import 'dart:math';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_wireguard_tunnel/flutter_wireguard_tunnel.dart';
import 'package:neos/core/constants/app_constants.dart';

import 'awg_profile.dart';

class PhoneProfiles extends ChangeNotifier {
  final FlutterSecureStorage _storage;
  final Dio _api;
  static const _vaultKey = 'neos_phone_v1';
  static const _pendingKey = 'neos_pending_v1';
  Map<String, dynamic>? _vault;
  bool busy = false;
  bool hasNewProfiles = false;
  String? message;
  bool get paired => _vault != null;
  String get label => _vault?['label'] as String? ?? '';
  List<Map<String, dynamic>> get profiles =>
      List<Map<String, dynamic>>.from(_vault?['profiles'] as List? ?? const []);

  PhoneProfiles({FlutterSecureStorage? storage, Dio? api})
    : _storage = storage ?? const FlutterSecureStorage(),
      _api =
          api ??
          Dio(
            BaseOptions(
              baseUrl: '${AppConstants.baseUrl}/phones/',
              sendTimeout: const Duration(seconds: 15),
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
              followRedirects: false,
            ),
          );

  Future<Map<String, dynamic>?> _read(String key) async {
    final text = await _storage.read(key: key);
    return text == null ? null : jsonDecode(text) as Map<String, dynamic>;
  }

  final _countries = <String, String>{};
  static const _countryKey = 'neos.countryOverrides.v1';
  static String _host(String endpoint) =>
      Uri.tryParse('vpn://$endpoint')?.host.toLowerCase() ?? '';
  String? overrideFor(String endpoint) => _countries[_host(endpoint)];
  Future<void> setCountry(String endpoint, String code) async {
    final host = _host(endpoint);
    if (host.isEmpty || (code.isNotEmpty && !countryNames.containsKey(code))) {
      throw const FormatException();
    }
    final next = {..._countries};
    if (code.isEmpty) {
      next.remove(host);
    } else {
      next[host] = code;
    }
    await _storage.write(key: _countryKey, value: jsonEncode(next));
    _countries
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  // Resolve only profiles already saved on this device. No network request.
  Future<void> loadCached() async {
    _vault ??= await _read(_vaultKey);
    try {
      final values = await _read(_countryKey);
      if (values != null) {
        for (final e in values.entries) {
          if (countryNames.containsKey(e.value)) {
            _countries[e.key] = e.value as String;
          }
        }
      }
    } on FormatException {
      /* A damaged label must not block profile sync. */
    }
  }

  Future<void> _save(Map<String, dynamic> value) async {
    final encoded = jsonEncode(value);
    if (_vault != null && jsonEncode(_vault) == encoded) return;
    await _storage.write(key: _vaultKey, value: encoded);
    _vault = value;
  }

  Future<Map<String, String>> _newKeys(int count) async {
    final keys = <String, String>{};
    final algorithm = X25519();
    for (var i = 0; i < count; i++) {
      final pair = await algorithm.newKeyPair();
      final bytes = List<int>.of(await pair.extractPrivateKeyBytes());
      bytes[0] &= 248;
      bytes[31] = (bytes[31] & 127) | 64;
      keys[base64Encode((await pair.extractPublicKey()).bytes)] = base64Encode(
        bytes,
      );
    }
    return keys;
  }

  Future<Map<String, dynamic>> _generate() async {
    final random = Random.secure();
    return {
      'token': base64Url
          .encode(List.generate(32, (_) => random.nextInt(256)))
          .replaceAll('=', ''),
      'keys': await _newKeys(8),
    };
  }

  String get email => _vault?['email'] as String? ?? '';
  String get deviceId => _vault?['device'] as String? ?? '';

  static String? validateEmail(String? input) {
    final email = (input ?? '').trim();
    final parts = email.split('@');
    if (email.length > 254 ||
        parts.length != 2 ||
        parts.first.isEmpty ||
        parts.first.length > 64 ||
        parts.first.startsWith('.') ||
        parts.first.endsWith('.') ||
        email.contains('..') ||
        RegExp(r'[\s<>\x00-\x1f\x7f]').hasMatch(email) ||
        !parts.last.contains('.') ||
        parts.last
            .split('.')
            .any(
              (label) =>
                  label.isEmpty ||
                  label.length > 63 ||
                  label.startsWith('-') ||
                  label.endsWith('-') ||
                  !RegExp(r'^[\p{L}\p{N}-]+$', unicode: true).hasMatch(label),
            )) {
      return tr(
        'Введите адрес целиком, например name@example.com',
        'Enter a complete email address, e.g. name@example.com',
      );
    }
    return null;
  }

  /// Send only the optional one-use receipt. The WireGuard configuration,
  /// including the private key and endpoint, stays on the phone.
  static String? qrReceipt(String profile) {
    final parsed = WireGuardConfig.parse(profile);
    if (base64Decode(parsed.serverPublicKey).length != 32 ||
        parsed.privateKey == null ||
        base64Decode(parsed.privateKey!).length != 32 ||
        !RegExp(r'^.+:\d{1,5}$').hasMatch(parsed.endpoint) ||
        int.parse(parsed.endpoint.split(':').last) < 1 ||
        int.parse(parsed.endpoint.split(':').last) > 65535) {
      throw const FormatException();
    }
    final marker = RegExp(
      r'^# NEOS-QR: ([A-Za-z0-9_-]{43})[ \t]*\r?$',
      multiLine: true,
    );
    final matches = marker.allMatches(profile);
    if (matches.isEmpty && !profile.contains('# NEOS-QR:')) return null;
    if (matches.length != 1) throw const FormatException();
    return matches.single.group(1);
  }

  Future<bool> enroll({String? address, String? qrProfile}) async {
    // Returning from the camera can trigger a simultaneous foreground refresh.
    final syncing = _syncing;
    if (syncing != null) await syncing;
    if (busy) return false;
    busy = true;
    message = null;
    notifyListeners();
    try {
      if (Uri.parse(_api.options.baseUrl).scheme != 'https') {
        message = tr(
          'Для привязки нужен защищённый адрес панели.',
          'Pairing requires HTTPS.',
        );
        return false;
      }
      await loadCached();
      final receipt = qrProfile == null ? null : qrReceipt(qrProfile);
      final normalized = (address ?? '').trim().toLowerCase();
      final initial = _vault == null;
      if (initial && validateEmail(normalized) != null) {
        message = validateEmail(normalized);
        return false;
      }
      if (!initial && qrProfile == null) return true;
      final cached = initial ? await _read(_pendingKey) : null;
      final device =
          _vault ??
          (cached?['email'] == normalized
              ? cached!
              : {...await _generate(), 'email': normalized});
      if (initial) {
        await _storage.write(key: _pendingKey, value: jsonEncode(device));
      }
      final response = await _api.post(
        'enroll',
        options: Options(
          headers: {'Authorization': 'Bearer ${device['token']}'},
        ),
        data: {
          'origin': qrProfile == null ? 'email' : 'qr',
          'platform': Platform.isIOS
              ? 'ios'
              : Platform.isAndroid
              ? 'android'
              : 'other',
          if (initial) 'email': normalized,
          if (initial) 'publicKeys': (device['keys'] as Map).keys.toList(),
          if (receipt != null) 'claim': receipt,
        },
      );
      final data = response.data['data'] as Map;
      await _save({
        ...device,
        'label': data['label'] as String,
        'device': data['device'] as String,
        if (initial) 'profiles': [],
      });
      if (initial) await _storage.delete(key: _pendingKey);
      message = qrProfile == null
          ? tr(
              'Приложение привязано. Теперь администратор может отправить профиль.',
              'App linked. Your administrator can now send a profile.',
            )
          : tr('Приложение привязано.', 'App linked.');
      return true;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 && paired) {
        await _storage.delete(key: _vaultKey);
        _vault = null;
      }
      message = switch (status) {
        400 when qrProfile != null => tr(
          'Проверьте почту и QR-код.',
          'Check email and QR code.',
        ),
        400 => tr('Проверьте электронную почту.', 'Check the email address.'),
        401 => tr(
          'Привязка отключена. Введите почту повторно.',
          'Pairing disabled. Enter email again.',
        ),
        404 => tr(
          'На сервере ещё нет привязки по почте. Обновите панель.',
          'Update the admin panel to enable email pairing.',
        ),
        409 when qrProfile != null => tr(
          'QR-код недоступен или закреплён за другим устройством. Проверьте почту или запросите новый QR-код.',
          'QR unavailable or already assigned. Check your email or request a new QR.',
        ),
        409 => tr(
          'Привязка отклонена. Обратитесь к администратору.',
          'Pairing declined. Contact your administrator.',
        ),
        429 => tr(
          'Слишком много попыток. Повторите через 10 минут.',
          'Too many attempts. Retry in 10 minutes.',
        ),
        _ => tr(
          'Нет связи с панелью. Проверьте интернет и повторите.',
          'Panel unavailable. Check your connection.',
        ),
      };
    } on FormatException {
      message = tr(
        'Проверьте QR-код WireGuard.',
        'Check the WireGuard QR code.',
      );
    } catch (_) {
      message = tr(
        'Не удалось сохранить привязку. Повторите попытку.',
        'Could not save pairing. Try again.',
      );
    } finally {
      busy = false;
      notifyListeners();
    }
    return false;
  }

  Future<File> downloadAppUpdate(
    int build,
    int size,
    void Function(int, int) progress,
  ) async {
    final token = _vault?['token'] as String?;
    if (token == null ||
        Uri.parse(_api.options.baseUrl).scheme != 'https' ||
        size <= 0 ||
        size > 250 * 1024 * 1024) {
      throw const FormatException();
    }
    final dir = Directory(
      '${(await getTemporaryDirectory()).path}/neos-update',
    );
    await dir.create(recursive: true);
    final file = File(
      '${dir.path}/${Platform.isIOS ? 'NEOS.ipa' : 'release.apk'}',
    );
    final cancel = CancelToken();
    await _api.download(
      Platform.isIOS ? 'ios-update/$build' : 'update/$build',
      file.path,
      cancelToken: cancel,
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
        followRedirects: false,
        receiveTimeout: const Duration(minutes: 3),
      ),
      onReceiveProgress: (current, total) {
        if (current > size || total > size) {
          cancel.cancel();
        } else {
          progress(current, size);
        }
      },
    );
    if (await file.length() != size) throw const FormatException();
    return file;
  }

  Map<String, dynamic>? androidUpdate;
  Map<String, dynamic>? iosUpdate;
  Map<String, dynamic>? get appUpdate =>
      Platform.isIOS ? iosUpdate : androidUpdate;

  Future<void>? _syncing;
  Future<void> sync({String? code}) {
    if (busy) return _syncing ?? Future<void>.value();
    return _syncing = _refresh(code: code).whenComplete(() => _syncing = null);
  }

  Future<void> _refresh({String? code}) async {
    if (busy) return;
    busy = true;
    hasNewProfiles = false;
    message = null;
    notifyListeners();
    try {
      if (Uri.parse(_api.options.baseUrl).scheme != 'https') {
        throw const FormatException();
      }
      await loadCached();
      if (_vault == null && code != null) {
        final normalized = code.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
        if (!RegExp(r'^[A-F0-9]{12}$').hasMatch(normalized)) {
          message = tr(
            'Введите все 12 символов кода из панели.',
            'Enter all 12 characters.',
          );
          return;
        }
        final cached = await _read(_pendingKey);
        final pending = cached != null && !cached.containsKey('email')
            ? cached
            : await _generate();
        await _storage.write(key: _pendingKey, value: jsonEncode(pending));
        final response = await _api.post(
          'pair',
          data: {
            'token': pending['token'],
            'code': normalized,
            'publicKeys': (pending['keys'] as Map).keys.toList(),
          },
        );
        await _save({
          ...pending,
          'label': response.data['data']['label'],
          'profiles': [],
        });
        await _storage.delete(key: _pendingKey);
      }
      final current = _vault;
      if (current == null) return;
      final options = Options(
        headers: {
          'Authorization': 'Bearer ${current['token']}',
          'X-Neos-Awg': '1',
        },
      );
      final response = await _api.get('profiles', options: options);
      final ios = response.data['data']['iosUpdate'];
      iosUpdate = ios is Map<String, dynamic> ? ios : null;
      final meta = response.data['data']['androidUpdate'];
      androidUpdate = meta is Map<String, dynamic> ? meta : null;
      final received = List<Map<String, dynamic>>.from(
        response.data['data']['profiles'] as List,
      );
      final oldIds = profiles.map((p) => p['id']).toSet();
      for (final p in received) {
        if (p['awg_box'] != null) {
          final secret = current['keys'][p['pub']] as String;
          p['awg'] = await openAwg(p, secret);
          p.remove('awg_box');
        } else {
          p.remove('awg');
          WireGuardConfig.parse(configuration(p));
        }
      }
      final available = response.data['data']['available'] as int? ?? 8;
      if (available < 0) throw const FormatException();
      final extra = available < 4
          ? await _newKeys(8 - available)
          : <String, String>{};
      final keys = Map<String, String>.from(current['keys'] as Map);
      final removed = <String>{};
      for (final field in ['withdrawn', 'pendingRevocations']) {
        final ids = response.data['data'][field];
        if (ids is List) removed.addAll(ids.whereType<String>());
      }
      final retainedKeys = received.map((p) => p['pub']).toSet();
      for (final previous in profiles) {
        if (removed.contains(previous['id']) &&
            !retainedKeys.contains(previous['pub'])) {
          keys.remove(previous['pub']);
        }
      }
      await _save({
        ...current,
        if (response.data['data']['email'] is String)
          'email': response.data['data']['email'],
        if (response.data['data']['device'] is String)
          'device': response.data['data']['device'],
        'keys': {...keys, ...extra},
        'profiles': received,
      });
      final added = received.where((p) => !oldIds.contains(p['id'])).length;
      if (added > 0) {
        hasNewProfiles = true;
        message = tr(
          'Новых профилей: $added. Выберите профиль в списке.',
          'New profiles: $added. Choose one from the list.',
        );
      }
      if (received.isNotEmpty || extra.isNotEmpty) {
        await _api.post(
          'received',
          options: options,
          data: {
            'ids': received.map((p) => p['id']).toList(),
            'publicKeys': extra.keys.toList(),
          },
        );
      }
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 401:
          await _storage.delete(key: _vaultKey);
          _vault = null;
          message = tr(
            'Привязка отключена. Введите почту для новой привязки.',
            'Pairing disabled. Enter email to pair again.',
          );
        case 403:
          message = tr(
            'Код неверный или истёк. Запросите новый в панели.',
            'Code invalid or expired. Request a new one.',
          );
        case 429:
          message = tr(
            'Слишком много попыток. Повторите через 10 минут.',
            'Too many attempts. Retry in 10 minutes.',
          );
        default:
          message = tr(
            'Синхронизация не завершена. Проверьте подключение и обновите список.',
            'Sync incomplete. Check your connection and refresh.',
          );
      }
    } catch (_) {
      message = tr(
        'Не удалось сохранить профили на устройстве. Повторите позже.',
        'Could not save profiles. Try again later.',
      );
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  static Future<Map<String, dynamic>> openAwg(
    Map<String, dynamic> p,
    String secret,
  ) async {
    final box = base64Decode(p['awg_box'] as String);
    if (box.length <= 60 || box.length > 65536) {
      throw const FormatException();
    }
    final algorithm = X25519();
    final pair = await algorithm.newKeyPairFromSeed(base64Decode(secret));
    final shared = await algorithm.sharedSecretKey(
      keyPair: pair,
      remotePublicKey: SimplePublicKey(
        box.sublist(0, 32),
        type: KeyPairType.x25519,
      ),
    );
    final key = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
      secretKey: shared,
      nonce: utf8.encode(p['id'] as String),
      info: utf8.encode('neos/awg-air/v1'),
    );
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox.fromConcatenation(
        box.sublist(32),
        nonceLength: 12,
        macLength: 16,
      ),
      secretKey: key,
    );
    final client = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
    final data = AwgProfile.validate({
      ...client,
      'client_priv_key': secret,
    }, (p['endpoint'] as String).split(':').first);
    if (data['endpoint'] != p['endpoint'] ||
        client['client_ip'] != p['address'] ||
        client['server_pub_key'] != p['server_key']) {
      throw const FormatException();
    }
    return client;
  }

  static VpnServerLocation? profileLocation(Map<String, dynamic> profile) =>
      VpnServerLocation.read({
        'country': profile['server_country'] ?? profile['country'],
        'code': profile['server_country_code'] ?? profile['country_code'],
      });

  VpnServerLocation? locationForServer(String endpoint, String serverKey) {
    if (endpoint.isEmpty || serverKey.isEmpty) return null;
    for (final profile in profiles) {
      if (profile['endpoint'] == endpoint &&
          profile['server_key'] == serverKey) {
        final location = profileLocation(profile);
        if (location != null) return location;
      }
    }
    return null;
  }

  static String revokeError(Object error) {
    final status = error is DioException ? error.response?.statusCode : null;
    return switch (status) {
      401 => tr(
        'Привязка телефона отключена. Проверьте раздел «Веб-панель».',
        'Device unlinked. Check Web panel settings.',
      ),
      404 => tr(
        'Панель не нашла профиль этого телефона. Обновите список.',
        'Profile not found for this device. Refresh the list.',
      ),
      409 => tr(
        'Отзыв сейчас недоступен. Проверьте управление узлом в панели или повторите позже.',
        'Revocation unavailable. Check node management or retry later.',
      ),
      429 => tr(
        'Слишком много попыток. Повторите через минуту.',
        'Too many attempts. Retry in a minute.',
      ),
      502 => tr(
        'Панель получила запрос, но не подтвердила отзыв на VPN-сервере. Профиль сохранён.',
        'The panel received the request but could not confirm VPN revocation. Profile kept.',
      ),
      _ => tr(
        'Нет подтверждения от панели. Обновите список профилей и повторите.',
        'No confirmation from the panel. Refresh profiles and retry.',
      ),
    };
  }

  Future<bool> revoke(String id) async {
    await _syncing;
    final current = _vault;
    if (busy || current == null || !profiles.any((p) => p['id'] == id)) {
      throw StateError('Profile unavailable');
    }
    busy = true;
    message = null;
    notifyListeners();
    try {
      final response = await _api.delete(
        'profiles/${Uri.encodeComponent(id)}',
        options: Options(
          headers: {'Authorization': 'Bearer ${current['token']}'},
        ),
      );
      final result = response.data['data'];
      final queued =
          response.statusCode == 202 &&
          result['queued'] == true &&
          result['revoked'] == false;
      if (!queued && result['revoked'] != true) {
        throw const FormatException();
      }
      final kept = profiles.where((p) => p['id'] != id).toList();
      final keys = Map<String, String>.from(current['keys'] as Map);
      final removedKey = profiles.firstWhere((p) => p['id'] == id)['pub'];
      if (!kept.any((p) => p['pub'] == removedKey)) {
        keys.remove(removedKey);
      }
      await _save({...current, 'profiles': kept, 'keys': keys});
      return queued;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  String configuration(Map<String, dynamic> p) {
    final location = profileLocation(p);
    final key = _vault?['keys'][p['pub']];
    if (p['awg'] != null && key is String) {
      return AwgProfile.standalone({
        ...p['awg'] as Map<String, dynamic>,
        'client_priv_key': key,
        if (location != null) VpnServerLocation.field: location.json,
      });
    }
    if (key is! String ||
        !RegExp(r'^[a-zA-Z0-9.-]+:[0-9]{1,5}$')
            .hasMatch(p['endpoint'] as String) ||
        !RegExp(r'^10\.77\.0\.\d{1,3}$').hasMatch(p['address'] as String) ||
        !RegExp(r'^[A-Za-z0-9+/]{43}=$').hasMatch(p['server_key'] as String)) {
      throw const FormatException();
    }
    return '''[Interface]
PrivateKey = $key
Address = ${p['address']}/32
DNS = 1.1.1.1

[Peer]
PublicKey = ${p['server_key']}
Endpoint = ${p['endpoint']}
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25${location == null ? '' : '\n${location.wgComment}'}''';
  }
}
