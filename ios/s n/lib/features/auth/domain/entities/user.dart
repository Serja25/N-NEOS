import 'package:equatable/equatable.dart';

class User extends Equatable {
  final String id;
  final String email;
  final String name;
  final String? phone;
  final String? avatarUrl;
  final bool emailVerified;
  final bool phoneVerified;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const User({
    required this.id,
    required this.email,
    required this.name,
    this.phone,
    this.avatarUrl,
    required this.emailVerified,
    required this.phoneVerified,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String,
      email: json['email'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      emailVerified: json['email_verified'] as bool? ?? false,
      phoneVerified: json['phone_verified'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'phone': phone,
      'avatar_url': avatarUrl,
      'email_verified': emailVerified,
      'phone_verified': phoneVerified,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        email,
        name,
        phone,
        avatarUrl,
        emailVerified,
        phoneVerified,
        isActive,
        createdAt,
        updatedAt,
      ];
}

class Device extends Equatable {
  final String id;
  final String userId;
  final String name;
  final String platform;
  final String model;
  final String osVersion;
  final String appVersion;
  final String publicKey;
  final String privateKey;
  final String? presharedKey;
  final String? allowedIps;
  final String? endpoint;
  final int? persistentKeepalive;
  final bool isActive;
  final bool isRevoked;
  final DateTime? revokedAt;
  final DateTime? lastHandshake;
  final int bytesReceived;
  final int bytesSent;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Device({
    required this.id,
    required this.userId,
    required this.name,
    required this.platform,
    required this.model,
    required this.osVersion,
    required this.appVersion,
    required this.publicKey,
    required this.privateKey,
    this.presharedKey,
    this.allowedIps,
    this.endpoint,
    this.persistentKeepalive,
    required this.isActive,
    required this.isRevoked,
    this.revokedAt,
    this.lastHandshake,
    required this.bytesReceived,
    required this.bytesSent,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      name: json['name'] as String,
      platform: json['platform'] as String,
      model: json['model'] as String,
      osVersion: json['os_version'] as String,
      appVersion: json['app_version'] as String,
      publicKey: json['public_key'] as String,
      privateKey: json['private_key'] as String,
      presharedKey: json['preshared_key'] as String?,
      allowedIps: json['allowed_ips'] as String?,
      endpoint: json['endpoint'] as String?,
      persistentKeepalive: json['persistent_keepalive'] as int?,
      isActive: json['is_active'] as bool? ?? true,
      isRevoked: json['is_revoked'] as bool? ?? false,
      revokedAt: json['revoked_at'] != null
          ? DateTime.parse(json['revoked_at'] as String)
          : null,
      lastHandshake: json['last_handshake'] != null
          ? DateTime.parse(json['last_handshake'] as String)
          : null,
      bytesReceived: json['bytes_received'] as int? ?? 0,
      bytesSent: json['bytes_sent'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'platform': platform,
      'model': model,
      'os_version': osVersion,
      'app_version': appVersion,
      'public_key': publicKey,
      'private_key': privateKey,
      'preshared_key': presharedKey,
      'allowed_ips': allowedIps,
      'endpoint': endpoint,
      'persistent_keepalive': persistentKeepalive,
      'is_active': isActive,
      'is_revoked': isRevoked,
      'revoked_at': revokedAt?.toIso8601String(),
      'last_handshake': lastHandshake?.toIso8601String(),
      'bytes_received': bytesReceived,
      'bytes_sent': bytesSent,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        userId,
        name,
        platform,
        model,
        osVersion,
        appVersion,
        publicKey,
        privateKey,
        presharedKey,
        allowedIps,
        endpoint,
        persistentKeepalive,
        isActive,
        isRevoked,
        revokedAt,
        lastHandshake,
        bytesReceived,
        bytesSent,
        createdAt,
        updatedAt,
      ];
}