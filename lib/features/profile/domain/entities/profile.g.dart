// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$UserProfileImpl _$$UserProfileImplFromJson(Map<String, dynamic> json) =>
    _$UserProfileImpl(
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

Map<String, dynamic> _$$UserProfileImplToJson(_$UserProfileImpl instance) =>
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

_$DeviceImpl _$$DeviceImplFromJson(Map<String, dynamic> json) => _$DeviceImpl(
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

Map<String, dynamic> _$$DeviceImplToJson(_$DeviceImpl instance) =>
    <String, dynamic>{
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

_$UpdateProfileRequestImpl _$$UpdateProfileRequestImplFromJson(
        Map<String, dynamic> json) =>
    _$UpdateProfileRequestImpl(
      name: json['name'] as String?,
      phone: json['phone'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
    );

Map<String, dynamic> _$$UpdateProfileRequestImplToJson(
        _$UpdateProfileRequestImpl instance) =>
    <String, dynamic>{
      'name': instance.name,
      'phone': instance.phone,
      'avatarUrl': instance.avatarUrl,
    };

_$ChangePasswordRequestImpl _$$ChangePasswordRequestImplFromJson(
        Map<String, dynamic> json) =>
    _$ChangePasswordRequestImpl(
      currentPassword: json['currentPassword'] as String,
      newPassword: json['newPassword'] as String,
    );

Map<String, dynamic> _$$ChangePasswordRequestImplToJson(
        _$ChangePasswordRequestImpl instance) =>
    <String, dynamic>{
      'currentPassword': instance.currentPassword,
      'newPassword': instance.newPassword,
    };

_$RegisterDeviceRequestImpl _$$RegisterDeviceRequestImplFromJson(
        Map<String, dynamic> json) =>
    _$RegisterDeviceRequestImpl(
      name: json['name'] as String,
      platform: json['platform'] as String,
      model: json['model'] as String,
      osVersion: json['osVersion'] as String,
      appVersion: json['appVersion'] as String,
      publicKey: json['publicKey'] as String,
      privateKey: json['privateKey'] as String?,
      presharedKey: json['presharedKey'] as String?,
    );

Map<String, dynamic> _$$RegisterDeviceRequestImplToJson(
        _$RegisterDeviceRequestImpl instance) =>
    <String, dynamic>{
      'name': instance.name,
      'platform': instance.platform,
      'model': instance.model,
      'osVersion': instance.osVersion,
      'appVersion': instance.appVersion,
      'publicKey': instance.publicKey,
      'privateKey': instance.privateKey,
      'presharedKey': instance.presharedKey,
    };
