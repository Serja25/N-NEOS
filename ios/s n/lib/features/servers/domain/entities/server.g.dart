// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$ServerImpl _$$ServerImplFromJson(Map<String, dynamic> json) => _$ServerImpl(
      id: json['id'] as String,
      name: json['name'] as String,
      hostname: json['hostname'] as String,
      country: json['country'] as String,
      countryCode: json['countryCode'] as String,
      city: json['city'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      load: (json['load'] as num).toInt(),
      capacity: (json['capacity'] as num).toInt(),
      status: $enumDecode(_$ServerStatusEnumMap, json['status']),
      protocols:
          (json['protocols'] as List<dynamic>).map((e) => e as String).toList(),
      isFavorite: json['isFavorite'] as bool,
      ping: (json['ping'] as num).toInt(),
      bandwidth: (json['bandwidth'] as num).toDouble(),
    );

Map<String, dynamic> _$$ServerImplToJson(_$ServerImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'hostname': instance.hostname,
      'country': instance.country,
      'countryCode': instance.countryCode,
      'city': instance.city,
      'latitude': instance.latitude,
      'longitude': instance.longitude,
      'load': instance.load,
      'capacity': instance.capacity,
      'status': _$ServerStatusEnumMap[instance.status]!,
      'protocols': instance.protocols,
      'isFavorite': instance.isFavorite,
      'ping': instance.ping,
      'bandwidth': instance.bandwidth,
    };

const _$ServerStatusEnumMap = {
  ServerStatus.online: 'online',
  ServerStatus.offline: 'offline',
  ServerStatus.maintenance: 'maintenance',
};

_$ServerGroupImpl _$$ServerGroupImplFromJson(Map<String, dynamic> json) =>
    _$ServerGroupImpl(
      country: json['country'] as String,
      countryCode: json['countryCode'] as String,
      servers: (json['servers'] as List<dynamic>)
          .map((e) => Server.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$$ServerGroupImplToJson(_$ServerGroupImpl instance) =>
    <String, dynamic>{
      'country': instance.country,
      'countryCode': instance.countryCode,
      'servers': instance.servers,
    };
