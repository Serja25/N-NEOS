import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

/// VPN connection status
enum VPNStatus {
  disconnected,
  connecting,
  connected,
  failed,
}

/// VPN connection statistics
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

  factory VPNStatistics.empty() => VPNStatistics(lastHandshake: DateTime.fromMillisecondsSinceEpoch(0));

  factory VPNStatistics.fromMap(Map<String, dynamic> map) => VPNStatistics(
    bytesSent: map['bytesSent'] ?? 0,
    bytesReceived: map['bytesReceived'] ?? 0,
    packetsSent: map['packetsSent'] ?? 0,
    packetsReceived: map['packetsReceived'] ?? 0,
    lastHandshake: DateTime.fromMillisecondsSinceEpoch((map['lastHandshake'] ?? 0).toInt()),
  );

  int get totalBytes => bytesSent + bytesReceived;
  String get formattedTotal => _formatBytes(totalBytes);
  String get formattedSent => _formatBytes(bytesSent);
  String get formattedReceived => _formatBytes(bytesReceived);

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

/// VPN Server model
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

  VPNServer({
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
    id: map['id'] ?? '',
    name: map['name'] ?? '',
    country: map['country'] ?? '',
    countryName: map['countryName'] ?? '',
    city: map['city'],
    latitude: (map['lat'] ?? 0).toDouble(),
    longitude: (map['lon'] ?? 0).toDouble(),
    load: map['load'] ?? 0,
    capacity: map['capacity'] ?? 100,
    endpoint: map['endpoint'] ?? '',
    publicKey: map['publicKey'] ?? '',
  );

  double get loadPercent => capacity > 0 ? load / capacity * 100 : 0;
  String get flagEmoji => _countryCodeToEmoji(country);

  static String _countryCodeToEmoji(String code) {
    return code.toUpperCase().codeUnits.map((c) => String.fromCharCode(c + 127397)).join();
  }
}

/// VPN Service - communicates with native iOS/Android VPN implementations
class VPNService {
  static const MethodChannel _channel = MethodChannel('nova_vpn/vpn');
  static const EventChannel _eventChannel = EventChannel('nova_vpn/vpn_events');

  static final StreamController<Map<String, dynamic>> _statusController =
      StreamController<Map<String, dynamic>>.broadcast();

  static Stream<Map<String, dynamic>> get statusStream => _statusController.stream;

  static bool _isInitialized = false;

  /// Initialize VPN service
  static Future<bool> initialize() async {
    if (_isInitialized) return true;
    try {
      final result = await _channel.invokeMethod('initialize');
      _isInitialized = result == true;
      _listenToEvents();
      return _isInitialized;
    } on PlatformException catch (e) {
      debugPrint('VPN initialize failed: ${e.message}');
      return false;
    }
  }

  /// Connect to VPN
  static Future<bool> connect() async {
    try {
      final result = await _channel.invokeMethod('connect');
      return result == true;
    } on PlatformException catch (e) {
      debugPrint('VPN connect failed: ${e.message}');
      rethrow;
    }
  }

  /// Disconnect from VPN
  static Future<bool> disconnect() async {
    try {
      final result = await _channel.invokeMethod('disconnect');
      return result == true;
    } on PlatformException catch (e) {
      debugPrint('VPN disconnect failed: ${e.message}');
      return false;
    }
  }

  /// Toggle VPN connection
  static Future<bool> toggle() async {
    try {
      final result = await _channel.invokeMethod('toggle');
      return result == true;
    } on PlatformException catch (e) {
      debugPrint('VPN toggle failed: ${e.message}');
      rethrow;
    }
  }

  /// Get current VPN status
  static Future<Map<String, dynamic>> getStatus() async {
    try {
      return await _channel.invokeMethod('getStatus');
    } on PlatformException catch (e) {
      debugPrint('VPN getStatus failed: ${e.message}');
      return {'status': 'disconnected', 'error': e.message};
    }
  }

  /// Get connection statistics
  static Future<VPNStatistics> getStatistics() async {
    try {
      final result = await _channel.invokeMethod('getStatistics');
      return VPNStatistics.fromMap(Map<String, dynamic>.from(result));
    } on PlatformException catch (e) {
      debugPrint('VPN getStatistics failed: ${e.message}');
      return VPNStatistics.empty();
    }
  }

  /// Get available servers
  static Future<List<VPNServer>> getServers() async {
    try {
      final result = await _channel.invokeMethod('getServers');
      final List<dynamic> servers = result['servers'] ?? [];
      return servers.map((s) => VPNServer.fromMap(Map<String, dynamic>.from(s))).toList();
    } on PlatformException catch (e) {
      debugPrint('VPN getServers failed: ${e.message}');
      return [];
    }
  }

  /// Select specific server
  static Future<bool> selectServer(String serverId) async {
    try {
      final result = await _channel.invokeMethod('selectServer', {'serverId': serverId});
      return result == true;
    } on PlatformException catch (e) {
      debugPrint('VPN selectServer failed: ${e.message}');
      return false;
    }
  }

  /// Enable/disable on-demand connection
  static Future<bool> setOnDemand(bool enabled) async {
    try {
      final result = await _channel.invokeMethod('setOnDemand', {'enabled': enabled});
      return result == true;
    } on PlatformException catch (e) {
      debugPrint('VPN setOnDemand failed: ${e.message}');
      return false;
    }
  }

  /// Request VPN permission
  static Future<bool> requestPermission() async {
    try {
      final result = await _channel.invokeMethod('requestPermission');
      return result == true;
    } on PlatformException catch (e) {
      debugPrint('VPN requestPermission failed: ${e.message}');
      return false;
    }
  }

  /// Listen to native status events
  static void _listenToEvents() {
    _eventChannel.receiveBroadcastStream().listen(
      (event) {
        _statusController.add(Map<String, dynamic>.from(event));
      },
      onError: (error) {
        debugPrint('VPN event stream error: $error');
      },
    );
  }

  /// Dispose resources
  static void dispose() {
    _statusController.close();
  }
}