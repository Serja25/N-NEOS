part of 'profile_bloc.dart';

enum ProfileStatus {
  initial,
  loading,
  success,
  failure,
}

enum UpdateStatus {
  initial,
  loading,
  success,
  failure,
}

enum PasswordStatus {
  initial,
  loading,
  success,
  failure,
}

enum DevicesStatus {
  initial,
  loading,
  success,
  failure,
}

class ProfileState extends Equatable {
  final ProfileStatus status;
  final UpdateStatus updateStatus;
  final PasswordStatus passwordStatus;
  final DevicesStatus devicesStatus;
  final UserProfile? profile;
  final List<Device> devices;
  final String? error;

  const ProfileState({
    this.status = ProfileStatus.initial,
    this.updateStatus = UpdateStatus.initial,
    this.passwordStatus = PasswordStatus.initial,
    this.devicesStatus = DevicesStatus.initial,
    this.profile,
    this.devices = const [],
    this.error,
  });

  const ProfileState.initial()
      : status = ProfileStatus.initial,
        updateStatus = UpdateStatus.initial,
        passwordStatus = PasswordStatus.initial,
        devicesStatus = DevicesStatus.initial,
        profile = null,
        devices = const [],
        error = null;

  ProfileState copyWith({
    ProfileStatus? status,
    UpdateStatus? updateStatus,
    PasswordStatus? passwordStatus,
    DevicesStatus? devicesStatus,
    UserProfile? profile,
    List<Device>? devices,
    String? error,
  }) {
    return ProfileState(
      status: status ?? this.status,
      updateStatus: updateStatus ?? this.updateStatus,
      passwordStatus: passwordStatus ?? this.passwordStatus,
      devicesStatus: devicesStatus ?? this.devicesStatus,
      profile: profile ?? this.profile,
      devices: devices ?? this.devices,
      error: error ?? this.error,
    );
  }

  @override
  List<Object?> get props => [
        status,
        updateStatus,
        passwordStatus,
        devicesStatus,
        profile,
        devices,
        error,
      ];
}