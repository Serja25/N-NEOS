import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/live_activity_preference.dart';

part 'settings_event.dart';
part 'settings_state.dart';

class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  SettingsBloc() : super(const SettingsState.initial()) {
    on<SettingsLoad>(_onLoad);
    on<SettingsUpdateAutoConnect>(_onUpdateAutoConnect);
    on<SettingsUpdateKillSwitch>(_onUpdateKillSwitch);
    on<SettingsUpdateWireGuard>(_onUpdateWireGuard);
    on<SettingsUpdateDNSProtection>(_onUpdateDNSProtection);
    on<SettingsUpdateTheme>(_onUpdateTheme);
    on<SettingsUpdateLocale>(_onUpdateLocale);
    on<SettingsUpdateAnimations>(_onUpdateAnimations);
    on<SettingsUpdateBatterySaver>(_onUpdateBatterySaver);
    on<SettingsUpdatePush>(_onUpdatePush);
    on<SettingsUpdateConnectionNotifications>(_onUpdateConnectionNotifications);
    on<SettingsUpdateSecurityNotifications>(_onUpdateSecurityNotifications);
    on<SettingsUpdateDynamicIsland>(_onUpdateDynamicIsland);
    on<SettingsReset>(_onReset);
  }

  Future<void> _onLoad(SettingsLoad event, Emitter<SettingsState> emit) async {
    emit(state.copyWith(status: SettingsStatus.loading));
    final islandEnabled = await LiveActivityPreference.read();
    emit(
      state.copyWith(
        status: SettingsStatus.loaded,
        dynamicIslandEnabled: islandEnabled ?? state.dynamicIslandEnabled,
      ),
    );
  }

  Future<void> _onUpdateAutoConnect(
    SettingsUpdateAutoConnect event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(autoConnect: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateKillSwitch(
    SettingsUpdateKillSwitch event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(killSwitch: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateWireGuard(
    SettingsUpdateWireGuard event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(useWireGuard: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateDNSProtection(
    SettingsUpdateDNSProtection event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(dnsProtection: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateTheme(
    SettingsUpdateTheme event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(themeMode: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateLocale(
    SettingsUpdateLocale event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(locale: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateAnimations(
    SettingsUpdateAnimations event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(animationsEnabled: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateBatterySaver(
    SettingsUpdateBatterySaver event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(batterySaver: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdatePush(
    SettingsUpdatePush event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(pushEnabled: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateConnectionNotifications(
    SettingsUpdateConnectionNotifications event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(connectionNotifications: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateSecurityNotifications(
    SettingsUpdateSecurityNotifications event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(securityNotifications: event.value));
    // TODO: Save to local storage
  }

  Future<void> _onUpdateDynamicIsland(
    SettingsUpdateDynamicIsland event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(dynamicIslandEnabled: event.value));
    await LiveActivityPreference.write(event.value);
  }

  Future<void> _onReset(
    SettingsReset event,
    Emitter<SettingsState> emit,
  ) async {
    emit(const SettingsState.initial());
    await LiveActivityPreference.write(state.dynamicIslandEnabled);
  }
}
