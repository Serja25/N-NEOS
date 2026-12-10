import 'package:freezed_annotation/freezed_annotation.dart';

part 'server.freezed.dart';
part 'server.g.dart';

@freezed
abstract class Server with _$Server {
  const factory Server({
    required String id,
    required String name,
    required String hostname,
    required String country,
    required String countryCode,
    required String city,
    required double latitude,
    required double longitude,
    required int load,
    required int capacity,
    required ServerStatus status,
    required List<String> protocols,
    required bool isFavorite,
    required int ping,
    required double bandwidth,
  }) = _Server;

  const Server._();

  factory Server.fromJson(Map<String, dynamic> json) => _$ServerFromJson(json);

  double get loadPercentage => capacity > 0 ? load / capacity : 0;
}

enum ServerStatus {
  @JsonValue('online')
  online,
  @JsonValue('offline')
  offline,
  @JsonValue('maintenance')
  maintenance,
}

@freezed
abstract class ServerGroup with _$ServerGroup {
  const factory ServerGroup({
    required String country,
    required String countryCode,
    required List<Server> servers,
  }) = _ServerGroup;

  factory ServerGroup.fromJson(Map<String, dynamic> json) => _$ServerGroupFromJson(json);
}