import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../domain/usecases/get_profile_usecase.dart';
import '../../domain/usecases/update_profile_usecase.dart';
import '../../domain/usecases/change_password_usecase.dart';
import '../../domain/usecases/register_device_usecase.dart';
import '../../domain/usecases/list_devices_usecase.dart';
import '../../domain/usecases/revoke_device_usecase.dart';
import '../../domain/entities/profile.dart';

part 'profile_event.dart';
part 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final GetProfileUseCase _getProfileUseCase;
  final UpdateProfileUseCase _updateProfileUseCase;
  final ChangePasswordUseCase _changePasswordUseCase;
  final RegisterDeviceUseCase _registerDeviceUseCase;
  final ListDevicesUseCase _listDevicesUseCase;
  final RevokeDeviceUseCase _revokeDeviceUseCase;

  ProfileBloc({
    required this._getProfileUseCase,
    required this._updateProfileUseCase,
    required this._changePasswordUseCase,
    required this._registerDeviceUseCase,
    required this._listDevicesUseCase,
    required this._revokeDeviceUseCase,
  }) : super(const ProfileState.initial()) {
    on<ProfileLoad>(_onLoad);
    on<ProfileUpdate>(_onUpdate);
    on<ProfileChangePassword>(_onChangePassword);
    on<ProfileLoadDevices>(_onLoadDevices);
    on<ProfileRegisterDevice>(_onRegisterDevice);
    on<ProfileRevokeDevice>(_onRevokeDevice);
  }

  Future<void> _onLoad(
    ProfileLoad event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.loading));
    final result = await _getProfileUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        status: ProfileStatus.failure,
        error: failure.message,
      )),
      (profile) => emit(state.copyWith(
        status: ProfileStatus.success,
        profile: profile,
      )),
    );
  }

  Future<void> _onUpdate(
    ProfileUpdate event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(updateStatus: UpdateStatus.loading, error: null));
    final result = await _updateProfileUseCase(
      name: event.name,
      phone: event.phone,
      avatarUrl: event.avatarUrl,
    );
    result.fold(
      (failure) => emit(state.copyWith(
        updateStatus: UpdateStatus.failure,
        error: failure.message,
      )),
      (profile) => emit(state.copyWith(
        updateStatus: UpdateStatus.success,
        profile: profile,
      )),
    );
  }

  Future<void> _onChangePassword(
    ProfileChangePassword event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(passwordStatus: PasswordStatus.loading, error: null));
    final result = await _changePasswordUseCase(event.currentPassword, event.newPassword);
    result.fold(
      (failure) => emit(state.copyWith(
        passwordStatus: PasswordStatus.failure,
        error: failure.message,
      )),
      (_) => emit(state.copyWith(
        passwordStatus: PasswordStatus.success,
      )),
    );
  }

  Future<void> _onLoadDevices(
    ProfileLoadDevices event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(devicesStatus: DevicesStatus.loading));
    final result = await _listDevicesUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        devicesStatus: DevicesStatus.failure,
        error: failure.message,
      )),
      (devices) => emit(state.copyWith(
        devicesStatus: DevicesStatus.success,
        devices: devices,
      )),
    );
  }

  Future<void> _onRegisterDevice(
    ProfileRegisterDevice event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(devicesStatus: DevicesStatus.loading, error: null));
    final result = await _registerDeviceUseCase(
      name: event.name,
      platform: event.platform,
      model: event.model,
      osVersion: event.osVersion,
      appVersion: event.appVersion,
      publicKey: event.publicKey,
      privateKey: event.privateKey,
      presharedKey: event.presharedKey,
    );
    result.fold(
      (failure) => emit(state.copyWith(
        devicesStatus: DevicesStatus.failure,
        error: failure.message,
      )),
      (device) {
        final updatedDevices = [...state.devices, device];
        emit(state.copyWith(
          devicesStatus: DevicesStatus.success,
          devices: updatedDevices,
        ));
      },
    );
  }

  Future<void> _onRevokeDevice(
    ProfileRevokeDevice event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(devicesStatus: DevicesStatus.loading));
    final result = await _revokeDeviceUseCase(event.deviceId);
    result.fold(
      (failure) => emit(state.copyWith(
        devicesStatus: DevicesStatus.failure,
        error: failure.message,
      )),
      (_) {
        final updatedDevices = state.devices.where((d) => d.id != event.deviceId).toList();
        emit(state.copyWith(
          devicesStatus: DevicesStatus.success,
          devices: updatedDevices,
        ));
      },
    );
  }
}