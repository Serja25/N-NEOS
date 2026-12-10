part of 'profile_bloc.dart';

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => [];
}

class ProfileLoad extends ProfileEvent {
  const ProfileLoad();
}

class ProfileUpdate extends ProfileEvent {
  final String? name;
  final String? phone;
  final String? avatarUrl;

  const ProfileUpdate({
    this.name,
    this.phone,
    this.avatarUrl,
  });

  @override
  List<Object?> get props => [name, phone, avatarUrl];
}

class ProfileChangePassword extends ProfileEvent {
  final String currentPassword;
  final String newPassword;

  const ProfileChangePassword({
    required this.currentPassword,
    required this.newPassword,
  });

  @override
  List<Object> get props => [currentPassword, newPassword];
}

class ProfileLoadDevices extends ProfileEvent {
  const ProfileLoadDevices();
}

class ProfileRegisterDevice extends ProfileEvent {
  final String name;
  final String platform;
  final String model;
  final String osVersion;
  final String appVersion;
  final String publicKey;
  final String? privateKey;
  final String? presharedKey;

  const ProfileRegisterDevice({
    required this.name,
    required this.platform,
    required this.model,
    required this.osVersion,
    required this.appVersion,
    required this.publicKey,
    this.privateKey,
    this.presharedKey,
  });

  @override
  List<Object?> get props => [
        name,
        platform,
        model,
        osVersion,
        appVersion,
        publicKey,
        privateKey,
        presharedKey,
      ];
}

class ProfileRevokeDevice extends ProfileEvent {
  final String deviceId;

  const ProfileRevokeDevice({required this.deviceId});

  @override
  List<Object> get props => [deviceId];
}