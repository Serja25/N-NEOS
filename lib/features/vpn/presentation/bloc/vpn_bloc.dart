import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/vpn_service.dart';

part 'vpn_event.dart';
part 'vpn_state.dart';

class VPNBloc extends Bloc<VPNEvent, VPNState> {
  StreamSubscription<Map<String, dynamic>>? _statusSubscription;

  final Future<bool> Function() _connect;
  final Future<bool> Function() _disconnect;
  int _operation = 0;
  bool _connectPending = false;
  bool _disconnectPending = false;

  VPNBloc({
    Future<bool> Function()? connect,
    Future<bool> Function()? disconnect,
  }) : _connect = connect ?? VPNService.connect,
       _disconnect = disconnect ?? VPNService.disconnect,
       super(const VPNState()) {
    on<VPNLocalReset>((event, emit) {
      _operation++;
      emit(const VPNState(isInitialized: true));
    });
    on<VPNInitialize>(_onInitialize);
    on<VPNConnect>(_onConnect);
    on<VPNProfileImported>(_onProfileImported);
    on<VPNDisconnect>(_onDisconnect);
    on<VPNToggle>(_onToggle);
    on<VPNServerSelected>(_onServerSelected);
    on<VPNStatusUpdated>(_onStatusUpdated);
    on<VPNStatisticsUpdated>(_onStatisticsUpdated);
    on<VPNServersLoaded>(_onServersLoaded);
    on<VPNOnDemandChanged>(_onOnDemandChanged);
    _statusSubscription = VPNService.statusStream.listen((status) {
      if (!isClosed) add(VPNStatusUpdated(status));
    });
  }

  Future<void> _onInitialize(
    VPNInitialize event,
    Emitter<VPNState> emit,
  ) async {
    emit(state.copyWith(status: VPNStatus.disconnected));
    try {
      final initialized = await VPNService.initialize();
      if (emit.isDone || isClosed) return;
      if (!initialized) {
        emit(
          state.copyWith(
            status: VPNStatus.failed,
            error: 'Не удалось инициализировать VPN-службу',
          ),
        );
        return;
      }
      emit(state.copyWith(isInitialized: true));

      final servers = await VPNService.getServers();
      if (emit.isDone || isClosed) return;
      add(VPNServersLoaded(servers));
      final savedServer = servers.firstOrNull;
      if (emit.isDone || isClosed) return;
      if (savedServer != null) {
        add(VPNProfileImported(savedServer));
      }
      final status = VPNService.currentStatus;
      if (!isClosed) add(VPNStatusUpdated(status));
    } catch (error) {
      emit(state.copyWith(status: VPNStatus.failed, error: error.toString()));
    }
  }

  Future<void> _onConnect(VPNConnect event, Emitter<VPNState> emit) async {
    if (_connectPending ||
        _disconnectPending ||
        state.isConnected ||
        state.isConnecting) {
      return;
    }
    _connectPending = true;
    final operation = ++_operation;
    emit(
      state.copyWith(
        status: VPNStatus.connecting,
        error: null,
        clearError: true,
      ),
    );
    try {
      final accepted = await _connect();
      if (operation != _operation || emit.isDone) return;
      if (!accepted) {
        emit(
          state.copyWith(
            status: VPNStatus.disconnected,
            error: 'Подтвердите добавление VPN-конфигурации на устройстве.',
          ),
        );
      }
      // Status will be updated via event stream
    } catch (e) {
      if (operation != _operation || emit.isDone) return;
      final message = e is PlatformException && e.message != null
          ? e.message!
          : e.toString();
      emit(state.copyWith(status: VPNStatus.failed, error: message));
    } finally {
      _connectPending = false;
    }
  }

  void _onProfileImported(VPNProfileImported event, Emitter<VPNState> emit) {
    emit(state.copyWith(selectedServer: event.server, clearError: true));
  }

  Future<void> _onDisconnect(
    VPNDisconnect event,
    Emitter<VPNState> emit,
  ) async {
    if (_disconnectPending) return;
    _disconnectPending = true;
    final operation = ++_operation;
    try {
      final stopped = await _disconnect();
      if (operation != _operation || emit.isDone) return;
      if (stopped) {
        emit(state.copyWith(status: VPNStatus.disconnected, clearError: true));
      } else if (!state.isDisconnected) {
        emit(state.copyWith(error: VPNState.stopError));
      }
    } catch (_) {
      if (operation == _operation && !emit.isDone) {
        emit(state.copyWith(error: VPNState.stopError));
      }
    } finally {
      _disconnectPending = false;
    }
  }

  Future<void> _onToggle(VPNToggle event, Emitter<VPNState> emit) async {
    if (state.status == VPNStatus.connected ||
        state.status == VPNStatus.connecting) {
      add(VPNDisconnect());
    } else {
      add(VPNConnect());
    }
  }

  Future<void> _onServerSelected(
    VPNServerSelected event,
    Emitter<VPNState> emit,
  ) async {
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

    final protocol = statusMap['activeProtocol'];
    final validProtocol = protocol == 'wg' || protocol == 'awg'
        ? protocol as String
        : null;
    emit(
      state.copyWith(
        status: newStatus,
        activeProtocol: validProtocol,
        clearActiveProtocol: validProtocol == null,
        currentServer:
            server ??
            (newStatus == VPNStatus.connected
                ? state.selectedServer
                : state.currentServer),
        error: statusMap['error'],
        clearError:
            statusMap['error'] == null &&
            (newStatus == VPNStatus.connected ||
                (newStatus == VPNStatus.disconnected &&
                    state.error == VPNState.stopError)),
      ),
    );

    // Fetch statistics when connected
    if (newStatus == VPNStatus.connected) {
      VPNService.getStatistics().then((stats) {
        if (!isClosed && state.isConnected) add(VPNStatisticsUpdated(stats));
      });
    }
  }

  void _onStatisticsUpdated(
    VPNStatisticsUpdated event,
    Emitter<VPNState> emit,
  ) {
    emit(state.copyWith(statistics: event.statistics));
  }

  void _onServersLoaded(VPNServersLoaded event, Emitter<VPNState> emit) {
    emit(state.copyWith(servers: event.servers));
  }

  Future<void> _onOnDemandChanged(
    VPNOnDemandChanged event,
    Emitter<VPNState> emit,
  ) async {
    final changed = await VPNService.setOnDemand(event.enabled);
    if (emit.isDone) return;
    if (!changed) {
      emit(state.copyWith(error: VPNState.demandError));
      return;
    }
    emit(state.copyWith(isOnDemandEnabled: event.enabled, clearError: true));
  }

  @override
  Future<void> close() {
    _statusSubscription?.cancel();
    return super.close();
  }
}
