import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../data/vpn_service.dart';

part 'vpn_event.dart';
part 'vpn_state.dart';

class VPNBloc extends Bloc<VPNEvent, VPNState> {
  StreamSubscription<Map<String, dynamic>>? _statusSubscription;

  VPNBloc() : super(const VPNState()) {
    on<VPNInitialize>(_onInitialize);
    on<VPNConnect>(_onConnect);
    on<VPNDisconnect>(_onDisconnect);
    on<VPNToggle>(_onToggle);
    on<VPNServerSelected>(_onServerSelected);
    on<VPNStatusUpdated>(_onStatusUpdated);
    on<VPNStatisticsUpdated>(_onStatisticsUpdated);
    on<VPNServersLoaded>(_onServersLoaded);
    on<VPNOnDemandChanged>(_onOnDemandChanged);
  }

  Future<void> _onInitialize(VPNInitialize event, Emitter<VPNState> emit) async {
    emit(state.copyWith(status: VPNStatus.connecting));
    try {
      final initialized = await VPNService.initialize();
      if (!initialized) {
        emit(state.copyWith(
          status: VPNStatus.failed,
          error: 'Не удалось инициализировать VPN-службу',
        ));
        return;
      }

      final servers = await VPNService.getServers();
      add(VPNServersLoaded(servers));
      final status = await VPNService.getStatus();
      add(VPNStatusUpdated(status));
    } catch (error) {
      emit(state.copyWith(
        status: VPNStatus.failed,
        error: error.toString(),
      ));
    }
  }

  Future<void> _onConnect(VPNConnect event, Emitter<VPNState> emit) async {
    emit(state.copyWith(status: VPNStatus.connecting, error: null));
    try {
      await VPNService.connect();
      // Status will be updated via event stream
    } catch (e) {
      emit(state.copyWith(status: VPNStatus.failed, error: e.toString()));
    }
  }

  Future<void> _onDisconnect(VPNDisconnect event, Emitter<VPNState> emit) async {
    await VPNService.disconnect();
    emit(state.copyWith(status: VPNStatus.disconnected, currentServer: null));
  }

  Future<void> _onToggle(VPNToggle event, Emitter<VPNState> emit) async {
    if (state.status == VPNStatus.connected || state.status == VPNStatus.connecting) {
      add(VPNDisconnect());
    } else {
      add(VPNConnect());
    }
  }

  Future<void> _onServerSelected(VPNServerSelected event, Emitter<VPNState> emit) async {
    final success = await VPNService.selectServer(event.server.id);
    if (success) {
      emit(state.copyWith(selectedServer: event.server));
    }
  }

  void _onStatusUpdated(VPNStatusUpdated event, Emitter<VPNState> emit) {
    final statusMap = event.status;
    final statusString = statusMap['status'] as String? ?? 'disconnected';

    VPNStatus newStatus;
    switch (statusString) {
      case 'connected':
        newStatus = VPNStatus.connected;
        break;
      case 'connecting':
        newStatus = VPNStatus.connecting;
        break;
      case 'failed':
        newStatus = VPNStatus.failed;
        break;
      default:
        newStatus = VPNStatus.disconnected;
    }

    final serverMap = statusMap['server'] as Map<String, dynamic>?;
    VPNServer? server;
    if (serverMap != null) {
      server = VPNServer(
        id: serverMap['id'] ?? '',
        name: serverMap['name'] ?? '',
        country: serverMap['country'] ?? '',
        countryName: '',
        city: serverMap['city'],
        latitude: 0,
        longitude: 0,
        load: serverMap['load'] ?? 0,
        capacity: serverMap['capacity'] ?? 100,
        endpoint: '',
        publicKey: '',
      );
    }

    emit(state.copyWith(
      status: newStatus,
      currentServer: server ?? state.currentServer,
      error: statusMap['error'],
    ));

    // Fetch statistics when connected
    if (newStatus == VPNStatus.connected) {
      VPNService.getStatistics().then((stats) {
        add(VPNStatisticsUpdated(stats));
      });
    }
  }

  void _onStatisticsUpdated(VPNStatisticsUpdated event, Emitter<VPNState> emit) {
    emit(state.copyWith(statistics: event.statistics));
  }

  void _onServersLoaded(VPNServersLoaded event, Emitter<VPNState> emit) {
    emit(state.copyWith(servers: event.servers));
  }

  Future<void> _onOnDemandChanged(VPNOnDemandChanged event, Emitter<VPNState> emit) async {
    await VPNService.setOnDemand(event.enabled);
    emit(state.copyWith(isOnDemandEnabled: event.enabled));
  }

  @override
  Future<void> close() {
    _statusSubscription?.cancel();
    return super.close();
  }
}
