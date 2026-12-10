part of 'auth_bloc.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthCheckStatus extends AuthEvent {
  const AuthCheckStatus();
}

class AuthLogin extends AuthEvent {
  final String email;
  final String password;

  const AuthLogin({
    required this.email,
    required this.password,
  });

  @override
  List<Object> get props => [email, password];
}

class AuthRegister extends AuthEvent {
  final String email;
  final String password;
  final String name;
  final String? phone;
  final String? promoCode;

  const AuthRegister({
    required this.email,
    required this.password,
    required this.name,
    this.phone,
    this.promoCode,
  });

  @override
  List<Object?> get props => [email, password, name, phone, promoCode];
}

class AuthLogout extends AuthEvent {
  const AuthLogout();
}

class AuthRefreshToken extends AuthEvent {
  const AuthRefreshToken();
}

class AuthForgotPassword extends AuthEvent {
  final String email;

  const AuthForgotPassword({required this.email});

  @override
  List<Object> get props => [email];
}

class AuthResetPassword extends AuthEvent {
  final String token;
  final String newPassword;

  const AuthResetPassword({
    required this.token,
    required this.newPassword,
  });

  @override
  List<Object> get props => [token, newPassword];
}

class AuthVerifyEmail extends AuthEvent {
  final String code;

  const AuthVerifyEmail({required this.code});

  @override
  List<Object> get props => [code];
}

class AuthVerifyPhone extends AuthEvent {
  final String code;

  const AuthVerifyPhone({required this.code});

  @override
  List<Object> get props => [code];
}

class AuthGetProfile extends AuthEvent {
  const AuthGetProfile();
}

class AuthUpdateProfile extends AuthEvent {
  final String? name;
  final String? phone;
  final String? avatarUrl;

  const AuthUpdateProfile({
    this.name,
    this.phone,
    this.avatarUrl,
  });

  @override
  List<Object?> get props => [name, phone, avatarUrl];
}

class AuthChangePassword extends AuthEvent {
  final String currentPassword;
  final String newPassword;

  const AuthChangePassword({
    required this.currentPassword,
    required this.newPassword,
  });

  @override
  List<Object> get props => [currentPassword, newPassword];
}

class AuthRegisterDevice extends AuthEvent {
  final String name;
  final String platform;
  final String model;
  final String osVersion;
  final String appVersion;
  final String publicKey;
  final String? privateKey;
  final String? presharedKey;

  const AuthRegisterDevice({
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

class AuthListDevices extends AuthEvent {
  const AuthListDevices();
}

class AuthRevokeDevice extends AuthEvent {
  final String deviceId;

  const AuthRevokeDevice({required this.deviceId});

  @override
  List<Object> get props => [deviceId];
}