import 'vpn_server_location.dart';

import 'package:cryptography/cryptography.dart' show Sha256;

import 'dart:convert';

import 'awg_profile.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_wireguard_tunnel/flutter_wireguard_tunnel.dart';
import 'package:neos/features/settings/data/live_activity_preference.dart';

/// VPN connection status.
enum VPNStatus { disconnected, connecting, connected, failed }

/// VPN connection statistics.
///
/// The current WireGuard tunnel package does not expose traffic counters, so
/// these values intentionally remain zero until native statistics are added.
class VPNStatistics {
  final int bytesSent;
  final int bytesReceived;
  final int packetsSent;
  final int packetsReceived;
  final DateTime? lastHandshake;

  const VPNStatistics({
    this.bytesSent = 0,
    this.bytesReceived = 0,
    this.packetsSent = 0,
    this.packetsReceived = 0,
    this.lastHandshake,
  });

  factory VPNStatistics.empty() => const VPNStatistics();

  factory VPNStatistics.fromMap(Map<String, dynamic> map) => VPNStatistics(
    bytesSent: (map['bytesSent'] as num?)?.toInt() ?? 0,
    bytesReceived: (map['bytesReceived'] as num?)?.toInt() ?? 0,
    packetsSent: (map['packetsSent'] as num?)?.toInt() ?? 0,
    packetsReceived: (map['packetsReceived'] as num?)?.toInt() ?? 0,
    lastHandshake: map['lastHandshake'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (map['lastHandshake'] as num).toInt(),
          ),
  );

  int get totalBytes => bytesSent + bytesReceived;
  String get formattedTotal => _formatBytes(totalBytes);
  String get formattedSent => _formatBytes(bytesSent);
  String get formattedReceived => _formatBytes(bytesReceived);

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

/// VPN server model used by the interface.
class VPNServer {
  final String id;
  final String name;
  final String country;
  final String countryName;
  final String? city;
  final double latitude;
  final double longitude;
  final int load;
  final int capacity;
  final String endpoint;
  final String publicKey;

  const VPNServer({
    required this.id,
    required this.name,
    required this.country,
    required this.countryName,
    this.city,
    required this.latitude,
    required this.longitude,
    required this.load,
    required this.capacity,
    required this.endpoint,
    required this.publicKey,
  });

  factory VPNServer.fromMap(Map<String, dynamic> map) => VPNServer(
    id: map['id'] as String? ?? '',
    name: map['name'] as String? ?? '',
    country: map['country'] as String? ?? '',
    countryName: map['countryName'] as String? ?? '',
    city: map['city'] as String?,
    latitude: (map['lat'] as num?)?.toDouble() ?? 0,
    longitude: (map['lon'] as num?)?.toDouble() ?? 0,
    load: (map['load'] as num?)?.toInt() ?? 0,
    capacity: (map['capacity'] as num?)?.toInt() ?? 100,
    endpoint: map['endpoint'] as String? ?? '',
    publicKey: map['publicKey'] as String? ?? '',
  );

  double get loadPercent => capacity > 0 ? load / capacity * 100 : 0;
  String get flagEmoji => country.isEmpty
      ? ''
      : country
            .toUpperCase()
            .codeUnits
            .map((code) => String.fromCharCode(code + 127397))
            .join();
}

/// Reads WireGuard profiles from QR codes and controls the platform tunnel.
///
/// The profile contains a private key, so it is kept in Keychain/secure
/// storage and is never written to logs or ordinary app preferences.
class VPNService {
  static const WireGuardTunnel _tunnel = WireGuardTunnel();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _profileKey = 'neos_wireguard_profile_v1';

  static final StreamController<Map<String, dynamic>> _statusController =
      StreamController<Map<String, dynamic>>.broadcast();
  static Stream<Map<String, dynamic>> get statusStream =>
      _statusController.stream;

  static Timer? _statusTimer;
  static bool _isInitialized = false;
  static VPNStatus _lastStatus = VPNStatus.disconnected;
  static String? _lastActiveProtocol;
  static bool _refreshingStatus = false;
  static int _statusRevision = 0;
  static bool _starting = false;
  static int _startGeneration = 0;
  static const _statusTimeout = Duration(seconds: 3);

  static Future<bool> initialize() async {
    if (!Platform.isIOS && !Platform.isAndroid) return false;

    try {
      _isInitialized = true;
      _statusTimer ??= Timer.periodic(
        const Duration(seconds: 2),
        (_) => _refreshStatus(),
      );
      await _refreshStatus();
      return true;
    } on PlatformException catch (error) {
      // Some platforms report an absent tunnel as a platform error. The app
      // can still import a profile and request system permission afterwards.
      debugPrint('VPN initialization failed: ${error.message}');
      _isInitialized = true;
      _statusTimer ??= Timer.periodic(
        const Duration(seconds: 2),
        (_) => _refreshStatus(),
      );
      _publish(VPNStatus.disconnected);
      return true;
    } catch (error) {
      debugPrint('VPN initialization failed: $error');
      return false;
    }
  }

  static Future<VPNServer?> getSavedServer() async {
    final profile = await _storage.read(key: _profileKey);
    if (profile == null || profile.trim().isEmpty) return null;
    return _serverFromProfile(profile);
  }

  /// Validates and securely saves a WireGuard Quick configuration.
  static Future<VPNServer> importProfile(
    String profile, {
    bool fromPanel = false,
  }) async {
    if (!profile.startsWith(AwgProfile.prefix)) {
      WireGuardConfig.parse(profile);
    }
    final server = _serverFromProfile(profile);
    if (server.endpoint.isEmpty || server.publicKey.isEmpty) {
      throw const FormatException(
        'В QR-коде отсутствуют адрес или ключ сервера WireGuard.',
      );
    }

    // Control Center may have stopped iOS while Flutter was suspended.
    // Release the previous system profile even if the cached status is down.
    if (Platform.isIOS || _lastStatus == VPNStatus.connected) {
      await _stopTunnel();
      _publish(VPNStatus.disconnected);
    }

    if (fromPanel) {
      final old = await _storage.read(key: _profileKey);
      if (await _storage.read(key: 'neos_saved_qr_v1') == null) {
        await _storage.write(key: 'neos_saved_qr_v1', value: old ?? '');
      }
    } else {
      await _storage.write(key: 'neos_saved_qr_v1', value: profile.trim());
    }
    // Keep the original text so optional WireGuard fields are preserved.
    await _storage.write(key: _profileKey, value: profile.trim());
    return server;
  }

  static Future<String?> savedQr() async {
    final qr = await _storage.read(key: 'neos_saved_qr_v1');
    return qr == null || qr.isEmpty ? null : qr;
  }

  static Future<bool> hasProfile() async =>
      (await _storage.read(key: _profileKey))?.trim().isNotEmpty ?? false;

  static const _pairs = 'neos_awg_pairs_v1';
  static Future<String> _pairId(WireGuardConfig wg) async {
    final identity = jsonEncode([
      wg.serverPublicKey,
      wg.address,
      wg.endpoint.split(':').first,
      wg.privateKey,
    ]);
    return base64Url.encode((await Sha256().hash(utf8.encode(identity))).bytes);
  }

  static Future<Map<String, dynamic>> _pairsMap() async =>
      jsonDecode(await _storage.read(key: _pairs) ?? '{}')
          as Map<String, dynamic>;
  static Future<WireGuardConfig?> _primary() async {
    final raw = await _storage.read(key: _profileKey);
    return raw == null ? null : WireGuardConfig.parse(raw);
  }

  static Future<String> protocolMode() async {
    if ((await _storage.read(key: _profileKey))
            ?.startsWith(AwgProfile.prefix) ==
        true) {
      return 'standalone';
    }
    final wg = await _primary();
    if (wg == null) {
      return 'missing';
    }
    return (await _pairsMap())[await _pairId(wg)]?['mode'] as String? ??
        'unpaired';
  }

  static Future<void> setProtocol(String mode, {String? qr}) async {
    final wg = await _primary();
    if (wg == null) {
      throw const FormatException();
    }
    final pairs = await _pairsMap();
    final id = await _pairId(wg);
    if (mode == 'remove') {
      pairs.remove(id);
    } else {
      final raw = qr ?? pairs[id]?['qr'] as String?;
      if (raw == null || !['auto', 'wg', 'awg'].contains(mode)) {
        throw const FormatException();
      }
      AwgProfile.decode(raw, wg.endpoint.split(':').first);
      pairs[id] = {'mode': mode, 'qr': raw};
    }
    await _storage.write(key: _pairs, value: jsonEncode(pairs));
  }

  static Future<void> removeProfile() async {
    await _storage.delete(key: _pairs);
    if (Platform.isIOS || _lastStatus == VPNStatus.connected) {
      await _stopTunnel();
    }
    await _storage.delete(key: _profileKey);
    await _storage.delete(key: 'neos_saved_qr_v1');
    _publish(VPNStatus.disconnected);
  }

  static Future<bool> connect() async {
    if (_starting) return true;
    final generation = ++_startGeneration;
    _starting = true;
    try {
      final profile = await _storage.read(key: _profileKey);
      if (generation != _startGeneration) return false;
      if (profile == null || profile.trim().isEmpty) {
        throw PlatformException(
          code: 'missing_profile',
          message: 'Сначала отсканируйте QR-код сервера.',
        );
      }
      _publish(VPNStatus.connecting);
      final allowed = await _tunnel.prepare();
      if (generation != _startGeneration) return false;
      if (!allowed) {
        _publish(VPNStatus.disconnected);
        return false;
      }
      if (profile.startsWith(AwgProfile.prefix)) {
        final awg = AwgProfile.readStandalone(profile);
        final args = Map<String, dynamic>.from(awg)..remove('parameters');
        args['neosAwg'] = awg;
        args['neosMode'] = 'awg';
        final started = await const MethodChannel('flutter_wireguard_tunnel')
            .invokeMethod<bool>('up', args);
        if (generation != _startGeneration) return false;
        if (started != true) {
          throw PlatformException(code: 'vpn_start_failed');
        }
        return true;
      }
      final wg = WireGuardConfig.parse(profile);
      final pair = Platform.isIOS
          ? (await _pairsMap())[await _pairId(wg)]
          : null;
      if (generation != _startGeneration) return false;
      if (!Platform.isIOS) {
        await _tunnel.start(wg);
      } else {
        final problem = wg.validate();
        if (problem != null) throw WireGuardException('bad_config', problem);
        final args = wg.toMap()..removeWhere((_, v) => v == null);
        if (pair != null && pair['mode'] != 'wg') {
          args['neosAwg'] = AwgProfile.decode(pair['qr'], wg.endpoint.split(':').first);
          args['neosMode'] = pair['mode'];
        }
        final started = await const MethodChannel('flutter_wireguard_tunnel')
            .invokeMethod<bool>('up', args);
        if (generation != _startGeneration) return false;
        if (started != true) {
          throw PlatformException(code: 'vpn_start_failed');
        }
      }
      return generation == _startGeneration;
    } catch (error) {
      if (generation != _startGeneration) return false;
      final message = _userFacingError(error);
      _publish(VPNStatus.failed, error: message);
      throw PlatformException(code: 'vpn_start_failed', message: message);
    } finally {
      _starting = false;
      // The next poll reconciles any native status that arrived during start.
      unawaited(_refreshStatus());
    }
  }

  static Future<void> _stopTunnel() async {
    if (!Platform.isIOS) return _tunnel.stop();
    var stopped = false;
    await LiveActivityPreference.beginManualDisconnect();
    try {
      await _tunnel.stop();
      stopped = true;
    } finally {
      await LiveActivityPreference.finishManualDisconnect(stopped);
    }
  }

  static Future<bool> disconnect() async {
    _startGeneration++;
    try {
      await _stopTunnel();
      _publish(VPNStatus.disconnected);
      return true;
    } catch (error) {
      debugPrint('VPN disconnect failed: $error');
      _publish(VPNStatus.failed, error: _userFacingError(error));
      return false;
    }
  }

  static Future<bool> toggle() async {
    if (_lastStatus == VPNStatus.connected ||
        _lastStatus == VPNStatus.connecting) {
      return disconnect();
    }
    return connect();
  }

  static Future<Map<String, dynamic>> getStatus() async {
    await _refreshStatus();
    return {
      'status': _statusName(_lastStatus),
      'activeProtocol': _lastActiveProtocol,
    };
  }

  static Future<VPNStatistics> getStatistics() async => VPNStatistics.empty();

  static Future<List<VPNServer>> getServers() async {
    final server = await getSavedServer();
    return server == null ? <VPNServer>[] : <VPNServer>[server];
  }

  static Future<bool> selectServer(String serverId) async {
    final server = await getSavedServer();
    return server?.id == serverId;
  }

  static Future<bool> setOnDemand(bool enabled) async => false;

  static Future<bool> requestPermission() async {
    try {
      return await _tunnel.prepare();
    } catch (error) {
      debugPrint('VPN permission request failed: $error');
      return false;
    }
  }

  static Future<void> _refreshStatus() async {
    if (!_isInitialized || _refreshingStatus || _starting) return;
    _refreshingStatus = true;
    final revision = _statusRevision;
    try {
      final tunnelState = Platform.isIOS
          ? await const MethodChannel('flutter_wireguard_tunnel')
                .invokeMethod<String>('state')
                .timeout(_statusTimeout)
          : (await _tunnel.state().timeout(_statusTimeout)).name;
      if (_starting || revision != _statusRevision) return;
      if (tunnelState == null) return;
      final stateName = tunnelState.toLowerCase();
      if (stateName == 'up' || stateName == 'connected') {
        final protocol = await _readActiveProtocol().timeout(
          _statusTimeout,
          onTimeout: () => null,
        );
        if (!_starting && revision == _statusRevision) {
          _publish(VPNStatus.connected, activeProtocol: protocol);
        }
      } else if (stateName == 'connecting' || stateName == 'reasserting') {
        _publish(VPNStatus.connecting);
      } else {
        _publish(VPNStatus.disconnected);
      }
    } catch (error) {
      debugPrint('VPN status update failed: $error');
      if (_starting || revision != _statusRevision) return;
      // A failed status read is not proof the tunnel disconnected.
    } finally {
      _refreshingStatus = false;
    }
  }

  static Future<String?> _readActiveProtocol() async {
    // The Android engine used in this build only implements WireGuard.
    if (Platform.isAndroid) return 'wg';
    if (!Platform.isIOS) return null;
    try {
      final result = await const MethodChannel('flutter_wireguard_tunnel')
          .invokeMethod<String>('neosActiveProtocol')
          .timeout(const Duration(seconds: 1));
      return result == 'wg' || result == 'awg' ? result : null;
    } catch (_) {
      // Older extensions may not support the query. Never guess.
      return null;
    }
  }

  static void _publish(
    VPNStatus status, {
    String? error,
    String? activeProtocol,
  }) {
    if (_lastStatus == status &&
        _lastActiveProtocol == activeProtocol &&
        error == null) {
      return;
    }
    _statusRevision++;
    _lastStatus = status;
    _lastActiveProtocol = activeProtocol;
    if (!_statusController.isClosed) {
      _statusController.add({
        'status': _statusName(status),
        'activeProtocol': activeProtocol,
        if (error != null) 'error': error,
      });
    }
  }

  static String _statusName(VPNStatus status) => switch (status) {
    VPNStatus.disconnected => 'disconnected',
    VPNStatus.connecting => 'connecting',
    VPNStatus.connected => 'connected',
    VPNStatus.failed => 'failed',
  };

  static VPNServer _serverFromProfile(String profile) {
    String valueFor(String key) {
      final escapedKey = RegExp.escape(key);
      final expression = RegExp(
        '^\\s*$escapedKey\\s*=\\s*(.*?)\\s*\$',
        caseSensitive: false,
        multiLine: true,
      );
      return expression.firstMatch(profile)?.group(1)?.trim() ?? '';
    }

    final awg = profile.startsWith(AwgProfile.prefix)
        ? AwgProfile.readStandalone(profile)
        : null;
    final location = awg == null
        ? VpnServerLocation.fromWireGuard(profile)
        : VpnServerLocation.read(
            (jsonDecode(profile.substring(AwgProfile.prefix.length))
                as Map)[VpnServerLocation.field],
          );
    final endpoint = awg?['endpoint'] as String? ?? valueFor('Endpoint');
    final publicKey =
        awg?['serverPublicKey'] as String? ?? valueFor('PublicKey');
    final displayName = awg != null
        ? 'AWG · $endpoint'
        : endpoint.isEmpty
        ? 'WireGuard'
        : endpoint;
    return VPNServer(
      id: endpoint.isEmpty ? 'wireguard-profile' : endpoint,
      name: displayName,
      country: location?.code ?? '',
      countryName: location?.country ?? '',
      latitude: 0,
      longitude: 0,
      load: 0,
      capacity: 100,
      endpoint: endpoint,
      publicKey: publicKey,
    );
  }

  static String _userFacingError(Object error) {
    if (error is WireGuardException) {
      final detail = error.message.trim();
      switch (error.code) {
        case 'no_extension':
          return 'В сборке iOS отсутствует расширение VPN. Обновите приложение.';
        case 'not_prepared':
          return 'Разрешите НЕОСЬ добавление конфигурации VPN в настройках iPhone.';
        case 'bad_config':
          return detail.isEmpty
              ? 'Профиль WireGuard некорректен.'
              : 'Профиль WireGuard: $detail';
        case 'failed':
          return detail.isEmpty
              ? 'iOS не смогла запустить VPN-туннель.'
              : 'Сбой запуска VPN: $detail';
        default:
          return detail.isEmpty
              ? 'Ошибка VPN (${error.code}).'
              : 'Ошибка VPN (${error.code}): $detail';
      }
    }

    final message = error is PlatformException ? error.message : null;
    if (message != null && message.isNotEmpty) return message;
    final text = error.toString();
    if (text.toLowerCase().contains('no_extension')) {
      return 'В сборке iOS отсутствует расширение VPN. Обновите приложение.';
    }
    if (text.toLowerCase().contains('not_prepared')) {
      return 'Разрешите НЕОСЬ добавление конфигурации VPN в настройках iPhone.';
    }
    return 'Не удалось запустить защищённое соединение.';
  }
}
