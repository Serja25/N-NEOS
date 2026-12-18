// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_UserProfile _$UserProfileFromJson(Map<String, dynamic> json) => _UserProfile(
  id: json['id'] as String,
  email: json['email'] as String,
  name: json['name'] as String,
  phone: json['phone'] as String?,
  avatarUrl: json['avatarUrl'] as String?,
  emailVerified: json['emailVerified'] as bool,
  phoneVerified: json['phoneVerified'] as bool,
  createdAt: DateTime.parse(json['createdAt'] as String),
  updatedAt: DateTime.parse(json['updatedAt'] as String),
  devices: (json['devices'] as List<dynamic>)
      .map((e) => Device.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$UserProfileToJson(_UserProfile instance) =>
    <String, dynamic>{
      'id': instance.id,
      'email': instance.email,
      'name': instance.name,
      'phone': instance.phone,
      'avatarUrl': instance.avatarUrl,
      'emailVerified': instance.emailVerified,
      'phoneVerified': instance.phoneVerified,
      'createdAt': instance.createdAt.toIso8601String(),
      'updatedAt': instance.updatedAt.toIso8601String(),
      'devices': instance.devices,
    };

_Device _$DeviceFromJson(Map<String, dynamic> json) => _Device(
  id: json['id'] as String,
  name: json['name'] as String,
  platform: json['platform'] as String,
  model: json['model'] as String,
  osVersion: json['osVersion'] as String,
  appVersion: json['appVersion'] as String,
  publicKey: json['publicKey'] as String,
  privateKey: json['privateKey'] as String?,
  presharedKey: json['presharedKey'] as String?,
  createdAt: DateTime.parse(json['createdAt'] as String),
  lastConnectedAt: json['lastConnectedAt'] == null
      ? null
      : DateTime.parse(json['lastConnectedAt'] as String),
  isActive: json['isActive'] as bool,
  isCurrentDevice: json['isCurrentDevice'] as bool,
);

Map<String, dynamic> _$DeviceToJson(_Device instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'platform': instance.platform,
  'model': instance.model,
  'osVersion': instance.osVersion,
  'appVersion': instance.appVersion,
  'publicKey': instance.publicKey,
  'privateKey': instance.privateKey,
  'presharedKey': instance.presharedKey,
  'createdAt': instance.createdAt.toIso8601String(),
  'lastConnectedAt': instance.lastConnectedAt?.toIso8601String(),
  'isActive': instance.isActive,
  'isCurrentDevice': instance.isCurrentDevice,
};

_UpdateProfileRequest _$UpdateProfileRequestFromJson(
  Map<String, dynamic> json,
) => _UpdateProfileRequest(
  name: json['name'] as String?,
  phone: json['phone'] as String?,
  avatarUrl: json['avatarUrl'] as String?,
);

Map<String, dynamic> _$UpdateProfileRequestToJson(
  _UpdateProfileRequest instance,
) => <String, dynamic>{
  'name': instance.name,
  'phone': instance.phone,
  'avatarUrl': instance.avatarUrl,
};

_ChangePasswordRequest _$ChangePasswordRequestFromJson(
  Map<String, dynamic> json,
) => _ChangePasswordRequest(
  currentPassword: json['currentPassword'] as String,
  newPassword: json['newPassword'] as String,
);

Map<String, dynamic> _$ChangePasswordRequestToJson(
  _ChangePasswordRequest instance,
) => <String, dynamic>{
  'currentPassword': instance.currentPassword,
  'newPassword': instance.newPassword,
};

_RegisterDeviceRequest _$RegisterDeviceRequestFromJson(
  Map<String, dynamic> json,
) => _RegisterDeviceRequest(
  name: json['name'] as String,
  platform: json['platform'] as String,
  model: json['model'] as String,
  osVersion: json['osVersion'] as String,
  appVersion: json['appVersion'] as String,
  publicKey: json['publicKey'] as String,
  privateKey: json['privateKey'] as String?,
  presharedKey: json['presharedKey'] as String?,
);

Map<String, dynamic> _$RegisterDeviceRequestToJson(
  _RegisterDeviceRequest instance,
) => <String, dynamic>{
  'name': instance.name,
  'platform': instance.platform,
  'model': instance.model,
  'osVersion': instance.osVersion,
  'appVersion': instance.appVersion,
  'publicKey': instance.publicKey,
  'privateKey': instance.privateKey,
  'presharedKey': instance.presharedKey,
};
