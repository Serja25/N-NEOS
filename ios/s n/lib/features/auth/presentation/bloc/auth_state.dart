part of 'auth_bloc.dart';

enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
}

enum PasswordResetStatus {
  initial,
  loading,
  success,
  failure,
}

enum VerificationStatus {
  initial,
  loading,
  success,
  failure,
}

enum ProfileStatus {
  initial,
  loading,
  success,
  failure,
}

enum PasswordChangeStatus {
  initial,
  loading,
  success,
  failure,
}

enum DeviceStatus {
  initial,
  loading,
  success,
  failure,
}

class AuthState extends Equatable {
  final AuthStatus status;
  final User? user;
  final String? error;
  final PasswordResetStatus passwordResetStatus;
  final VerificationStatus verificationStatus;
  final ProfileStatus profileStatus;
  final PasswordChangeStatus passwordChangeStatus;
  final DeviceStatus deviceStatus;
  final List<Device> devices;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.error,
    this.passwordResetStatus = PasswordResetStatus.initial,
    this.verificationStatus = VerificationStatus.initial,
    this.profileStatus = ProfileStatus.initial,
    this.passwordChangeStatus = PasswordChangeStatus.initial,
    this.deviceStatus = DeviceStatus.initial,
    this.devices = const [],
  });

  const AuthState.initial()
      : status = AuthStatus.initial,
        user = null,
        error = null,
        passwordResetStatus = PasswordResetStatus.initial,
        verificationStatus = VerificationStatus.initial,
        profileStatus = ProfileStatus.initial,
        passwordChangeStatus = PasswordChangeStatus.initial,
        deviceStatus = DeviceStatus.initial,
        devices = const [];

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    String? error,
    PasswordResetStatus? passwordResetStatus,
    VerificationStatus? verificationStatus,
    ProfileStatus? profileStatus,
    PasswordChangeStatus? passwordChangeStatus,
    DeviceStatus? deviceStatus,
    List<Device>? devices,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      error: error ?? this.error,
      passwordResetStatus: passwordResetStatus ?? this.passwordResetStatus,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      profileStatus: profileStatus ?? this.profileStatus,
      passwordChangeStatus: passwordChangeStatus ?? this.passwordChangeStatus,
      deviceStatus: deviceStatus ?? this.deviceStatus,
      devices: devices ?? this.devices,
    );
  }

  @override
  List<Object?> get props => [
        status,
        user,
        error,
        passwordResetStatus,
        verificationStatus,
        profileStatus,
        passwordChangeStatus,
        deviceStatus,
        devices,
      ];
}