import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/services.dart';

class VPNPlatformChannel {
  static const MethodChannel _methodChannel = MethodChannel('nova_vpn/vpn');
  static const EventChannel _eventChannel = EventChannel('nova_vpn/vpn_events');

  static VPNPlatformChannel? _instance;
  static VPNPlatformChannel get instance => _instance ??= VPNPlatformChannel._();

  VPNPlatformChannel._();

  Stream<VPNState>? _stateStream;
  StreamController<VPNState>? _stateController;

  static void initialize() {
    _instance = VPNPlatformChannel._();
    _instance!._stateController = StreamController<VPNState>.broadcast();
    _instance!._stateStream = _instance!._stateController!.stream;

    _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is Map) {
          final state = VPNState.fromMap(Map<String, dynamic>.from(event));
          _instance!._stateController?.add(state);
        }
      },
      onError: (error) {
        developer.log(
          'VPN event channel error',
          name: 'VPNPlatformChannel',
          error: error,
        );
      },
    );
  }

  // Connect to VPN
  Future<VPNResult> connect({
    required String config,
    required String serverId,
    String? interfaceName,
    int? mtu,
    bool? killSwitch,
  }) async {
    try {
      final result = await _methodChannel.invokeMethod('connect', {
        'config': config,
        'server_id': serverId,
        'interface_name': interfaceName ?? 'nova_vpn',
        'mtu': mtu ?? 1420,
        'kill_switch': killSwitch ?? true,
      });
      return VPNResult.fromMap(Map<String, dynamic>.from(result));
    } on PlatformException catch (e) {
      return VPNResult(success: false, error: e.message ?? 'Platform error');
    }
  }

  // Disconnect from VPN
  Future<VPNResult> disconnect() async {
    try {
      final result = await _methodChannel.invokeMethod('disconnect');
      return VPNResult.fromMap(Map<String, dynamic>.from(result));
    } on PlatformException catch (e) {
      return VPNResult(success: false, error: e.message ?? 'Platform error');
    }
  }

  // Get current VPN state
  Future<VPNState> getState() async {
    try {
      final result = await _methodChannel.invokeMethod('get_state');
      return VPNState.fromMap(Map<String, dynamic>.from(result));
    } on PlatformException catch (e) {
      return VPNState(
        status: VPNStatus.disconnected,
        error: e.message ?? 'Platform error',
      );
    }
  }

  // Get traffic statistics
  Future<VPNTrafficStats> getTrafficStats() async {
    try {
      final result = await _methodChannel.invokeMethod('get_traffic_stats');
      return VPNTrafficStats.fromMap(Map<String, dynamic>.from(result));
    } on PlatformException {
      return VPNTrafficStats(
        rxBytes: 0,
        txBytes: 0,
        rxPackets: 0,
        txPackets: 0,
      );
    }
  }

  // Check if VPN permission is granted
  Future<bool> isPermissionGranted() async {
    try {
      final result = await _methodChannel.invokeMethod('is_permission_granted');
      return result as bool? ?? false;
    } on PlatformException {
      return false;
    }
  }

  // Request VPN permission
  Future<bool> requestPermission() async {
    try {
      final result = await _methodChannel.invokeMethod('request_permission');
      return result as bool? ?? false;
    } on PlatformException {
      return false;
    }
  }

  // Get VPN interface details (for debugging)
  Future<Map<String, dynamic>?> getInterfaceDetails() async {
    try {
      final result = await _methodChannel.invokeMethod('get_interface_details');
      return Map<String, dynamic>.from(result as Map);
    } on PlatformException {
      return null;
    }
  }

  // Stream of VPN state changes
  Stream<VPNState> get stateStream => _stateStream!;

  void dispose() {
    _stateController?.close();
    _stateController = null;
    _stateStream = null;
  }
}

enum VPNStatus {
  disconnected,
  connecting,
  connected,
  disconnecting,
  reconnecting,
  error,
  permissionRequired,
}

class VPNState {
  final VPNStatus status;
  final String? serverId;
  final String? serverName;
  final String? serverCountry;
  final DateTime? connectedAt;
  final Duration? sessionDuration;
  final String? error;
  final bool isReconnecting;
  final int reconnectAttempt;

  VPNState({
    required this.status,
    this.serverId,
    this.serverName,
    this.serverCountry,
    this.connectedAt,
    this.sessionDuration,
    this.error,
    this.isReconnecting = false,
    this.reconnectAttempt = 0,
  });

  factory VPNState.fromMap(Map<String, dynamic> map) {
    final statusName = map['status'] as String? ?? 'disconnected';
    return VPNState(
      status: statusName == 'permission_required'
          ? VPNStatus.permissionRequired
          : VPNStatus.values.byName(statusName),
      serverId: map['server_id'] as String?,
      serverName: map['server_name'] as String?,
      serverCountry: map['server_country'] as String?,
      connectedAt: map['connected_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['connected_at'] as int)
          : null,
      sessionDuration: map['session_duration_ms'] != null
          ? Duration(milliseconds: map['session_duration_ms'] as int)
          : null,
      error: map['error'] as String?,
      isReconnecting: map['is_reconnecting'] as bool? ?? false,
      reconnectAttempt: map['reconnect_attempt'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'status': status == VPNStatus.permissionRequired ? 'permission_required' : status.name,
      'server_id': serverId,
      'server_name': serverName,
      'server_country': serverCountry,
      'connected_at': connectedAt?.millisecondsSinceEpoch,
      'session_duration_ms': sessionDuration?.inMilliseconds,
      'error': error,
      'is_reconnecting': isReconnecting,
      'reconnect_attempt': reconnectAttempt,
    };
  }

  bool get isConnected => status == VPNStatus.connected;
  bool get isConnecting => status == VPNStatus.connecting || status == VPNStatus.reconnecting;
  bool get isDisconnected => status == VPNStatus.disconnected;
  bool get hasError => status == VPNStatus.error;
}

class VPNResult {
  final bool success;
  final String? error;
  final String? message;

  VPNResult({required this.success, this.error, this.message});

  factory VPNResult.fromMap(Map<String, dynamic> map) {
    return VPNResult(
      success: map['success'] as bool? ?? false,
      error: map['error'] as String?,
      message: map['message'] as String?,
    );
  }
}

class VPNTrafficStats {
  final int rxBytes;
  final int txBytes;
  final int rxPackets;
  final int txPackets;

  VPNTrafficStats({
    required this.rxBytes,
    required this.txBytes,
    required this.rxPackets,
    required this.txPackets,
  });

  factory VPNTrafficStats.fromMap(Map<String, dynamic> map) {
    return VPNTrafficStats(
      rxBytes: map['rx_bytes'] as int? ?? 0,
      txBytes: map['tx_bytes'] as int? ?? 0,
      rxPackets: map['rx_packets'] as int? ?? 0,
      txPackets: map['tx_packets'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'rx_bytes': rxBytes,
      'tx_bytes': txBytes,
      'rx_packets': rxPackets,
      'tx_packets': txPackets,
    };
  }

  String get rxFormatted => _formatBytes(rxBytes);
  String get txFormatted => _formatBytes(txBytes);
  String get totalFormatted => _formatBytes(rxBytes + txBytes);

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}