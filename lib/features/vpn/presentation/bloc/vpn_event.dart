part of 'vpn_bloc.dart';

abstract class VPNEvent extends Equatable {
  const VPNEvent();

  @override
  List<Object?> get props => [];
}

class VPNInitialize extends VPNEvent {}

class VPNConnect extends VPNEvent {}

class VPNProfileImported extends VPNEvent {
  final VPNServer server;
  const VPNProfileImported(this.server);

  @override
  List<Object?> get props => [server.id];
}

class VPNDisconnect extends VPNEvent {}

class VPNToggle extends VPNEvent {}

class VPNServerSelected extends VPNEvent {
  final VPNServer server;
  const VPNServerSelected(this.server);

  @override
  List<Object?> get props => [server];
}

class VPNStatusUpdated extends VPNEvent {
  final Map<String, dynamic> status;
  const VPNStatusUpdated(this.status);

  @override
  List<Object?> get props => [status];
}

class VPNStatisticsUpdated extends VPNEvent {
  final VPNStatistics statistics;
  const VPNStatisticsUpdated(this.statistics);

  @override
  List<Object?> get props => [statistics];
}

class VPNServersLoaded extends VPNEvent {
  final List<VPNServer> servers;
  const VPNServersLoaded(this.servers);

  @override
  List<Object?> get props => [servers];
}

class VPNOnDemandChanged extends VPNEvent {
  final bool enabled;
  const VPNOnDemandChanged(this.enabled);

  @override
  List<Object?> get props => [enabled];
}

class VPNLocalReset extends VPNEvent {}
