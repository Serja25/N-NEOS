import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/register_usecase.dart';
import '../../domain/usecases/logout_usecase.dart';
import '../../domain/usecases/refresh_token_usecase.dart';
import '../../domain/usecases/check_auth_status_usecase.dart';
import '../../domain/usecases/forgot_password_usecase.dart';
import '../../domain/usecases/reset_password_usecase.dart';
import '../../domain/usecases/verify_email_usecase.dart';
import '../../domain/usecases/verify_phone_usecase.dart';
import '../../domain/usecases/get_profile_usecase.dart';
import '../../domain/usecases/update_profile_usecase.dart';
import '../../domain/usecases/change_password_usecase.dart';
import '../../domain/usecases/register_device_usecase.dart';
import '../../domain/usecases/list_devices_usecase.dart';
import '../../domain/usecases/revoke_device_usecase.dart';
import '../../domain/entities/user.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final LoginUseCase _loginUseCase;
  final RegisterUseCase _registerUseCase;
  final LogoutUseCase _logoutUseCase;
  final RefreshTokenUseCase _refreshTokenUseCase;
  final CheckAuthStatusUseCase _checkAuthStatusUseCase;
  final ForgotPasswordUseCase _forgotPasswordUseCase;
  final ResetPasswordUseCase _resetPasswordUseCase;
  final VerifyEmailUseCase _verifyEmailUseCase;
  final VerifyPhoneUseCase _verifyPhoneUseCase;
  final GetProfileUseCase _getProfileUseCase;
  final UpdateProfileUseCase _updateProfileUseCase;
  final ChangePasswordUseCase _changePasswordUseCase;
  final RegisterDeviceUseCase _registerDeviceUseCase;
  final ListDevicesUseCase _listDevicesUseCase;
  final RevokeDeviceUseCase _revokeDeviceUseCase;

  AuthBloc({
    required this._loginUseCase,
    required this._registerUseCase,
    required this._logoutUseCase,
    required this._refreshTokenUseCase,
    required this._checkAuthStatusUseCase,
    required this._forgotPasswordUseCase,
    required this._resetPasswordUseCase,
    required this._verifyEmailUseCase,
    required this._verifyPhoneUseCase,
    required this._getProfileUseCase,
    required this._updateProfileUseCase,
    required this._changePasswordUseCase,
    required this._registerDeviceUseCase,
    required this._listDevicesUseCase,
    required this._revokeDeviceUseCase,
  }) : super(const AuthState.initial()) {
    on<AuthCheckStatus>(_onCheckStatus);
    on<AuthLogin>(_onLogin);
    on<AuthRegister>(_onRegister);
    on<AuthLogout>(_onLogout);
    on<AuthRefreshToken>(_onRefreshToken);
    on<AuthForgotPassword>(_onForgotPassword);
    on<AuthResetPassword>(_onResetPassword);
    on<AuthVerifyEmail>(_onVerifyEmail);
    on<AuthVerifyPhone>(_onVerifyPhone);
    on<AuthGetProfile>(_onGetProfile);
    on<AuthUpdateProfile>(_onUpdateProfile);
    on<AuthChangePassword>(_onChangePassword);
    on<AuthRegisterDevice>(_onRegisterDevice);
    on<AuthListDevices>(_onListDevices);
    on<AuthRevokeDevice>(_onRevokeDevice);
  }

  Future<void> _onCheckStatus(
    AuthCheckStatus event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading));
    final result = await _checkAuthStatusUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        status: AuthStatus.unauthenticated,
        error: failure.message,
      )),
      (user) => emit(state.copyWith(
        status: user != null ? AuthStatus.authenticated : AuthStatus.unauthenticated,
        user: user,
      )),
    );
  }

  Future<void> _onLogin(
    AuthLogin event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading, error: null));
    final result = await _loginUseCase(event.email, event.password);
    result.fold(
      (failure) => emit(state.copyWith(
        status: AuthStatus.unauthenticated,
        error: failure.message,
      )),
      (user) => emit(state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
      )),
    );
  }

  Future<void> _onRegister(
    AuthRegister event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading, error: null));
    final result = await _registerUseCase(
      email: event.email,
      password: event.password,
      name: event.name,
      phone: event.phone,
      promoCode: event.promoCode,
    );
    result.fold(
      (failure) => emit(state.copyWith(
        status: AuthStatus.unauthenticated,
        error: failure.message,
      )),
      (user) => emit(state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
      )),
    );
  }

  Future<void> _onLogout(
    AuthLogout event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading));
    await _logoutUseCase();
    emit(const AuthState.initial());
  }

  Future<void> _onRefreshToken(
    AuthRefreshToken event,
    Emitter<AuthState> emit,
  ) async {
    final result = await _refreshTokenUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        status: AuthStatus.unauthenticated,
        error: failure.message,
      )),
      (user) => emit(state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
      )),
    );
  }

  Future<void> _onForgotPassword(
    AuthForgotPassword event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(passwordResetStatus: PasswordResetStatus.loading, error: null));
    final result = await _forgotPasswordUseCase(event.email);
    result.fold(
      (failure) => emit(state.copyWith(
        passwordResetStatus: PasswordResetStatus.failure,
        error: failure.message,
      )),
      (_) => emit(state.copyWith(
        passwordResetStatus: PasswordResetStatus.success,
      )),
    );
  }

  Future<void> _onResetPassword(
    AuthResetPassword event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(passwordResetStatus: PasswordResetStatus.loading, error: null));
    final result = await _resetPasswordUseCase(event.token, event.newPassword);
    result.fold(
      (failure) => emit(state.copyWith(
        passwordResetStatus: PasswordResetStatus.failure,
        error: failure.message,
      )),
      (_) => emit(state.copyWith(
        passwordResetStatus: PasswordResetStatus.success,
      )),
    );
  }

  Future<void> _onVerifyEmail(
    AuthVerifyEmail event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(verificationStatus: VerificationStatus.loading, error: null));
    final result = await _verifyEmailUseCase(event.code);
    result.fold(
      (failure) => emit(state.copyWith(
        verificationStatus: VerificationStatus.failure,
        error: failure.message,
      )),
      (_) => emit(state.copyWith(
        verificationStatus: VerificationStatus.success,
      )),
    );
  }

  Future<void> _onVerifyPhone(
    AuthVerifyPhone event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(verificationStatus: VerificationStatus.loading, error: null));
    final result = await _verifyPhoneUseCase(event.code);
    result.fold(
      (failure) => emit(state.copyWith(
        verificationStatus: VerificationStatus.failure,
        error: failure.message,
      )),
      (_) => emit(state.copyWith(
        verificationStatus: VerificationStatus.success,
      )),
    );
  }

  Future<void> _onGetProfile(
    AuthGetProfile event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(profileStatus: ProfileStatus.loading));
    final result = await _getProfileUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        profileStatus: ProfileStatus.failure,
        error: failure.message,
      )),
      (user) => emit(state.copyWith(
        profileStatus: ProfileStatus.success,
        user: user,
      )),
    );
  }

  Future<void> _onUpdateProfile(
    AuthUpdateProfile event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(profileStatus: ProfileStatus.loading));
    final result = await _updateProfileUseCase(
      name: event.name,
      phone: event.phone,
      avatarUrl: event.avatarUrl,
    );
    result.fold(
      (failure) => emit(state.copyWith(
        profileStatus: ProfileStatus.failure,
        error: failure.message,
      )),
      (user) => emit(state.copyWith(
        profileStatus: ProfileStatus.success,
        user: user,
      )),
    );
  }

  Future<void> _onChangePassword(
    AuthChangePassword event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(passwordChangeStatus: PasswordChangeStatus.loading, error: null));
    final result = await _changePasswordUseCase(
      currentPassword: event.currentPassword,
      newPassword: event.newPassword,
    );
    result.fold(
      (failure) => emit(state.copyWith(
        passwordChangeStatus: PasswordChangeStatus.failure,
        error: failure.message,
      )),
      (_) => emit(state.copyWith(
        passwordChangeStatus: PasswordChangeStatus.success,
      )),
    );
  }

  Future<void> _onRegisterDevice(
    AuthRegisterDevice event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(deviceStatus: DeviceStatus.loading, error: null));
    final result = await _registerDeviceUseCase(
      name: event.name,
      platform: event.platform,
      model: event.model,
      osVersion: event.osVersion,
      appVersion: event.appVersion,
      publicKey: event.publicKey,
      privateKey: event.privateKey ?? '',
      presharedKey: event.presharedKey,
    );
    result.fold(
      (failure) => emit(state.copyWith(
        deviceStatus: DeviceStatus.failure,
        error: failure.message,
      )),
      (_) => emit(state.copyWith(
        deviceStatus: DeviceStatus.success,
      )),
    );
  }

  Future<void> _onListDevices(
    AuthListDevices event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(deviceStatus: DeviceStatus.loading));
    final result = await _listDevicesUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        deviceStatus: DeviceStatus.failure,
        error: failure.message,
      )),
      (devices) => emit(state.copyWith(
        deviceStatus: DeviceStatus.success,
        devices: devices,
      )),
    );
  }

  Future<void> _onRevokeDevice(
    AuthRevokeDevice event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(deviceStatus: DeviceStatus.loading));
    final result = await _revokeDeviceUseCase(event.deviceId);
    result.fold(
      (failure) => emit(state.copyWith(
        deviceStatus: DeviceStatus.failure,
        error: failure.message,
      )),
      (_) {
        final updatedDevices = state.devices.where((d) => d.id != event.deviceId).toList();
        emit(state.copyWith(
          deviceStatus: DeviceStatus.success,
          devices: updatedDevices,
        ));
      },
    );
  }
}