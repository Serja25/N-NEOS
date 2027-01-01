part of 'vpn_bloc.dart';

enum VPNStatus { disconnected, connecting, connected, failed }

class VPNState extends Equatable {
  static const stopError = 'Не удалось отключить VPN.';
  static const demandError = 'Автоподключение недоступно.';
  final VPNStatus status;
  final List<VPNServer> servers;
  final VPNServer? currentServer;
  final VPNServer? selectedServer;
  final VPNStatistics statistics;
  final String? error;
  final String? activeProtocol;
  final bool isOnDemandEnabled;
  final bool isInitialized;

  const VPNState({
    this.status = VPNStatus.disconnected,
    this.servers = const [],
    this.currentServer,
    this.selectedServer,
    this.statistics = const VPNStatistics(
      bytesSent: 0,
      bytesReceived: 0,
      packetsSent: 0,
      packetsReceived: 0,
      lastHandshake: null,
    ),
    this.error,
    this.activeProtocol,
    this.isOnDemandEnabled = false,
    this.isInitialized = false,
  });

  factory VPNState.initial() => const VPNState();

  VPNState copyWith({
    VPNStatus? status,
    List<VPNServer>? servers,
    VPNServer? currentServer,
    VPNServer? selectedServer,
    VPNStatistics? statistics,
    String? error,
    String? activeProtocol,
    bool clearActiveProtocol = false,
    bool clearError = false,
    bool? isOnDemandEnabled,
    bool? isInitialized,
  }) {
    return VPNState(
      status: status ?? this.status,
      servers: servers ?? this.servers,
      currentServer: currentServer ?? this.currentServer,
      selectedServer: selectedServer ?? this.selectedServer,
      statistics: statistics ?? this.statistics,
      error: clearError ? null : error ?? this.error,
      activeProtocol:
          clearActiveProtocol || (status ?? this.status) != VPNStatus.connected
          ? null
          : activeProtocol ?? this.activeProtocol,
      isOnDemandEnabled: isOnDemandEnabled ?? this.isOnDemandEnabled,
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }

  bool get isConnected => status == VPNStatus.connected;
  bool get isConnecting => status == VPNStatus.connecting;
  bool get isDisconnected => status == VPNStatus.disconnected;
  bool get hasError => error != null;

  @override
  List<Object?> get props => [
    status,
    servers,
    currentServer,
    selectedServer,
    statistics,
    error,
    activeProtocol,
    isOnDemandEnabled,
    isInitialized,
  ];
}
