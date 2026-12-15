import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_wireguard_tunnel/flutter_wireguard_tunnel.dart';
import 'package:neos/core/constants/app_constants.dart';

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

  Future<void> _save(Map<String, dynamic> value) async {
    await _storage.write(key: _vaultKey, value: jsonEncode(value));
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

  Future<void> sync({String? code}) async {
    if (busy) return;
    busy = true;
    hasNewProfiles = false;
    message = null;
    notifyListeners();
    try {
      if (Uri.parse(_api.options.baseUrl).scheme != 'https') {
        throw const FormatException();
      }
      _vault ??= await _read(_vaultKey);
      if (_vault == null && code != null) {
        final normalized = code.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
        if (!RegExp(r'^[A-F0-9]{12}$').hasMatch(normalized)) {
          message = 'Введите все 12 символов кода из панели.';
          return;
        }
        final pending = await _read(_pendingKey) ?? await _generate();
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
        headers: {'Authorization': 'Bearer ${current['token']}'},
      );
      final response = await _api.get('profiles', options: options);
      final received = List<Map<String, dynamic>>.from(
        response.data['data']['profiles'] as List,
      );
      final oldIds = profiles.map((p) => p['id']).toSet();
      for (final p in received) {
        WireGuardConfig.parse(configuration(p));
      }
      final available = response.data['data']['available'] as int? ?? 8;
      if (available < 0 || available > 8) throw const FormatException();
      final extra = available < 4
          ? await _newKeys(8 - available)
          : <String, String>{};
      await _save({
        ...current,
        'keys': {...Map<String, String>.from(current['keys'] as Map), ...extra},
        'profiles': received,
      });
      final added = received.where((p) => !oldIds.contains(p['id'])).length;
      if (added > 0) {
        hasNewProfiles = true;
        message = 'Новых профилей: $added. Выберите профиль в списке.';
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
          message = 'Привязка отключена. Запросите новый код.';
        case 403:
          message = 'Код неверный или истёк. Запросите новый в панели.';
        case 429:
          message = 'Слишком много попыток. Повторите через 10 минут.';
        default:
          message = 'Синхронизация не завершена. Проверьте подключение и обновите список.';
      }
    } catch (_) {
      message = 'Не удалось сохранить профили на iPhone. Повторите позже.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  String configuration(Map<String, dynamic> p) {
    final key = _vault?['keys'][p['pub']];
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
PersistentKeepalive = 25''';
  }
}
