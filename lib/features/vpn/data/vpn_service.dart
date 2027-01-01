import 'vpn_server_location.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:cryptography/cryptography.dart' show Sha256;

import 'dart:convert';

import 'awg_profile.dart';
import 'phone_profiles.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_wireguard_tunnel/flutter_wireguard_tunnel.dart';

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
      StreamController<Map<String, dynamic>>.broadcast(
        onListen: _updatePolling,
        onCancel: _stopPolling,
      );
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

  static bool _foreground = true;

  static void _stopPolling() {
    _statusTimer?.cancel();
    _statusTimer = null;
  }

  static void _updatePolling() {
    if (!_foreground || !_isInitialized || !_statusController.hasListener) {
      _stopPolling();
      return;
    }
    _statusTimer ??= Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_refreshStatus()),
    );
  }

  static void setForeground(bool active) {
    _foreground = active;
    _updatePolling();
  }

  static Future<bool> initialize() async {
    if (!Platform.isIOS && !Platform.isAndroid) return false;
    _isInitialized = true;
    _updatePolling();
    await _refreshStatus();
    return true;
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

  // Reference the WG key in the secure inbox without copying it.
  static Future<String> _awgId(String profile) async =>
      'standalone:${base64Url.encode((await Sha256().hash(utf8.encode(profile))).bytes)}';

  static Future<Map<String, WireGuardConfig>> _wireGuards(
    String profile,
  ) async {
    final host = (AwgProfile.readStandalone(profile)['endpoint'] as String)
        .split(':')
        .first;
    final result = <String, WireGuardConfig>{};
    Future<void> add(String raw) async {
      if (raw.startsWith(AwgProfile.prefix)) return;
      final wg = WireGuardConfig.parse(raw);
      if (wg.endpoint.split(':').first != host ||
          wg.privateKey == null ||
          wg.validate() != null) {
        return;
      }
      result[await _pairId(wg)] = wg;
    }

    final inbox = PhoneProfiles();
    try {
      await inbox.loadCached();
      for (final p in inbox.profiles) {
        if (p['awg'] != null) continue;
        try {
          await add(inbox.configuration(p));
        } catch (_) {
          continue;
        }
      }
    } finally {
      inbox.dispose();
    }
    final qr = await savedQr();
    if (qr != null) {
      try {
        await add(qr);
      } catch (_) {
        /* Ignore obsolete imports. */
      }
    }
    return result;
  }

  static Future<({String mode, String? selected, Map<String, String> labels})>
  standaloneOptions() async {
    final profile = await _storage.read(key: _profileKey);
    if (profile == null || !profile.startsWith(AwgProfile.prefix)) {
      throw const FormatException();
    }
    final saved = (await _pairsMap())[await _awgId(profile)];
    final choices = await _wireGuards(profile);
    final selected = saved?['wg'] as String?;
    final valid = choices.containsKey(selected);
    return (
      mode: valid ? saved['mode'] as String : 'awg',
      selected: valid
          ? selected
          : (choices.length == 1 ? choices.keys.first : null),
      labels: choices.map(
        (id, wg) => MapEntry(id, 'WG · ${wg.address} · ${wg.endpoint}'),
      ),
    );
  }

  static Future<void> setStandaloneMode(String mode, String? wgId) async {
    final profile = await _storage.read(key: _profileKey);
    if (profile == null ||
        !profile.startsWith(AwgProfile.prefix) ||
        !['auto', 'awg', 'wg'].contains(mode)) {
      throw const FormatException();
    }
    final pairs = await _pairsMap();
    final id = await _awgId(profile);
    if (mode == 'awg') {
      pairs.remove(id);
    } else {
      if (!(await _wireGuards(profile)).containsKey(wgId)) {
        throw const FormatException();
      }
      pairs[id] = {'mode': mode, 'wg': wgId};
    }
    await _storage.write(key: _pairs, value: jsonEncode(pairs));
  }

  static Future<Map<String, dynamic>> standaloneArguments(
    String profile,
  ) async {
    final awg = AwgProfile.readStandalone(profile);
    final choice = (await _pairsMap())[await _awgId(profile)];
    if (choice != null &&
        (choice['mode'] == 'wg' || choice['mode'] == 'auto')) {
      final wg = (await _wireGuards(profile))[choice['wg']];
      if (wg != null) {
        final args = wg.toMap()..removeWhere((_, v) => v == null);
        if (choice['mode'] == 'auto') {
          args['neosAwg'] = awg;
          args['neosMode'] = 'auto';
        }
        return args;
      }
    }
    return (Map<String, dynamic>.from(awg)..remove('parameters'))
      ..['neosAwg'] = awg
      ..['neosMode'] = 'awg';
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
    await _storage.write(key: 'neos_saved_qr_v1', value: '');
    _publish(VPNStatus.disconnected);
  }

  static Future<bool> connect() async {
    if (_starting) return true;
    final generation = ++_startGeneration;
    _starting = true;
    try {
      final attempt = _startProfile(generation);
      if (!Platform.isIOS && !Platform.isAndroid) return await attempt;
      return await attempt.timeout(const Duration(seconds: 45));
    } on TimeoutException {
      if (generation != _startGeneration) return false;
      ++_startGeneration;
      try {
        await _stopTunnel();
      } catch (_) {
        // Reconcile the actual system state below.
      }
      if (generation + 1 != _startGeneration) return false;
      const message =
          "Служба VPN не ответила за 45 секунд. Проверьте разрешение VPN и повторите.";
      _publish(VPNStatus.failed, error: message);
      throw PlatformException(code: "vpn_start_timeout", message: message);
    } finally {
      _starting = false;
      unawaited(_refreshStatus());
    }
  }

  static Future<bool> _startProfile(int generation) async {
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
      final direct =
          (Platform.isAndroid || Platform.isIOS) &&
          ((await SharedPreferences.getInstance()).getBool('neos.directRU') ??
              false);
      if (generation != _startGeneration) return false;
      if (profile.startsWith(AwgProfile.prefix)) {
        final args = await standaloneArguments(profile);
        if (direct) args['directRU'] = true;
        if (generation != _startGeneration) return false;
        final started = await _startNative(args);
        if (generation != _startGeneration) return false;
        if (started != true) {
          throw PlatformException(code: 'vpn_start_failed');
        }
        return true;
      }
      final wg = WireGuardConfig.parse(profile);
      final pair = Platform.isIOS || Platform.isAndroid
          ? (await _pairsMap())[await _pairId(wg)]
          : null;
      if (generation != _startGeneration) return false;
      if (!direct &&
          !Platform.isIOS &&
          (pair == null || pair['mode'] == 'wg')) {
        await _tunnel.start(wg);
      } else {
        final problem = wg.validate();
        if (problem != null) throw WireGuardException('bad_config', problem);
        final args = wg.toMap()..removeWhere((_, v) => v == null);
        if (direct) args['directRU'] = true;
        if (pair != null && pair['mode'] != 'wg') {
          args['neosAwg'] = AwgProfile.decode(
            pair['qr'],
            wg.endpoint.split(':').first,
          );
          args['neosMode'] = pair['mode'];
        }
        final started = await _startNative(args);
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
    }
  }

  static const _androidAwg = MethodChannel('neos/awg');

  static Future<bool?> _startNative(Map<String, dynamic> args) {
    final channel =
        Platform.isAndroid &&
            (args['neosAwg'] != null || args['directRU'] == true)
        ? _androidAwg
        : const MethodChannel('flutter_wireguard_tunnel');
    return channel.invokeMethod<bool>('up', args);
  }

  static Future<String> _androidState() async {
    final state = await _androidAwg
        .invokeMethod<String>('state')
        .timeout(_statusTimeout);
    if (state != null && state != 'down') return state;
    final wg = (await _tunnel.state().timeout(_statusTimeout)).name;
    return wg == 'up' || wg == 'connected' ? 'up:wg' : wg;
  }

  static Future<void> _stopTunnel() async {
    if (Platform.isAndroid) {
      await _androidAwg.invokeMethod<bool>('down').timeout(_statusTimeout);
    }
    await _tunnel.stop().timeout(const Duration(seconds: 10));
  }

  static Future<bool> disconnect() async {
    _startGeneration++;
    try {
      if (Platform.isIOS) {
        final stopped = await const MethodChannel('flutter_wireguard_tunnel')
            .invokeMethod<bool>('neosPause')
            .timeout(const Duration(seconds: 10));
        if (stopped != true) {
          await _refreshStatus();
          return false;
        }
      } else {
        await _stopTunnel();
      }
      _publish(VPNStatus.disconnected);
      return true;
    } catch (error) {
      // A rejected stop does not prove that the tunnel went down.
      debugPrint('VPN disconnect failed: ${error.runtimeType}');
      await _refreshStatus();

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
    return currentStatus;
  }

  static Map<String, dynamic> get currentStatus => {
    'status': _statusName(_lastStatus),
    'activeProtocol': _lastActiveProtocol,
  };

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
                .invokeMethod<String>('neosState')
                .timeout(_statusTimeout)
          : await _androidState();
      if (_starting || revision != _statusRevision) return;
      if (tunnelState == null) return;
      final parts = tunnelState.toLowerCase().split(':');
      final stateName = parts.first;
      if (stateName == 'up' || stateName == 'connected') {
        _publish(
          VPNStatus.connected,
          activeProtocol: parts.length == 2 ? parts.last : null,
        );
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

  static Future<String?> selectedProfile() => _storage.read(key: _profileKey);

  static bool matchesProfile(String? current, String candidate) {
    if (current == null || current.isEmpty) return false;
    if (current.trim() == candidate.trim()) return true;
    if (current.startsWith(AwgProfile.prefix) !=
        candidate.startsWith(AwgProfile.prefix)) {
      return false;
    }
    try {
      if (current.startsWith(AwgProfile.prefix)) {
        final a = AwgProfile.readStandalone(current);
        final b = AwgProfile.readStandalone(candidate);
        return a['endpoint'] == b['endpoint'] &&
            a['privateKey'] != null &&
            a['privateKey'] == b['privateKey'] &&
            a['serverPublicKey'] == b['serverPublicKey'];
      }
      final a = WireGuardConfig.parse(current);
      final b = WireGuardConfig.parse(candidate);
      return a.endpoint == b.endpoint &&
          a.privateKey != null &&
          a.privateKey == b.privateKey &&
          a.serverPublicKey == b.serverPublicKey;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> forgetRevoked(String profile) async {
    final selected = matchesProfile(await selectedProfile(), profile);
    if (selected) {
      await _storage.delete(key: _profileKey);
      if (Platform.isIOS) {
        try {
          await _stopTunnel();
        } catch (_) {
          /* Already revoked on VPS. */
        }
      }
    }
    if (matchesProfile(await savedQr(), profile)) {
      await _storage.write(key: 'neos_saved_qr_v1', value: '');
    }
    return selected;
  }

  static Future<String?> preferredProtocol() async {
    final mode = await protocolMode();
    if (mode == 'missing') return null;
    final chosen = mode == 'standalone'
        ? (await standaloneOptions()).mode
        : mode;
    return chosen == 'awg'
        ? 'AWG'
        : chosen == 'auto'
        ? 'WG / AWG'
        : 'WG';
  }

  static String profileEndpoint(String profile) {
    try {
      return _serverFromProfile(profile).endpoint;
    } catch (_) {
      return '';
    }
  }

  static String? profileCountry(String profile) {
    try {
      return _serverFromProfile(profile).country;
    } catch (_) {
      return null;
    }
  }

  static String? profileLabel(String profile) {
    try {
      final endpoint = _serverFromProfile(profile).endpoint.trim();
      if (!RegExp(r'^(?:[a-zA-Z0-9._-]+|\[[a-fA-F0-9:]+\]):[0-9]{1,5}$')
          .hasMatch(endpoint)) {
        return null;
      }
      final port = int.parse(endpoint.split(':').last);
      if (port < 1 || port > 65535) return null;
      final protocol = profile.startsWith(AwgProfile.prefix) ? 'AWG' : 'WG';
      return '$protocol · $endpoint';
    } catch (_) {
      return null;
    }
  }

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
          return 'Разрешите НЕОСЬ добавление конфигурации VPN в настройках устройства.';
        case 'bad_config':
          return detail.isEmpty
              ? 'Профиль WireGuard некорректен.'
              : 'Профиль WireGuard: $detail';
        case 'failed':
          return detail.isEmpty
              ? 'Не удалось запустить VPN-туннель.'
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
      return 'Разрешите НЕОСЬ добавление конфигурации VPN в настройках устройства.';
    }
    return 'Не удалось запустить защищённое соединение.';
  }
}
