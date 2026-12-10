// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'server.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

Server _$ServerFromJson(Map<String, dynamic> json) {
  return _Server.fromJson(json);
}

/// @nodoc
mixin _$Server {
  String get id => throw _privateConstructorUsedError;
  String get name => throw _privateConstructorUsedError;
  String get hostname => throw _privateConstructorUsedError;
  String get country => throw _privateConstructorUsedError;
  String get countryCode => throw _privateConstructorUsedError;
  String get city => throw _privateConstructorUsedError;
  double get latitude => throw _privateConstructorUsedError;
  double get longitude => throw _privateConstructorUsedError;
  int get load => throw _privateConstructorUsedError;
  int get capacity => throw _privateConstructorUsedError;
  ServerStatus get status => throw _privateConstructorUsedError;
  List<String> get protocols => throw _privateConstructorUsedError;
  bool get isFavorite => throw _privateConstructorUsedError;
  int get ping => throw _privateConstructorUsedError;
  double get bandwidth => throw _privateConstructorUsedError;

  /// Serializes this Server to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of Server
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ServerCopyWith<Server> get copyWith => throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ServerCopyWith<$Res> {
  factory $ServerCopyWith(Server value, $Res Function(Server) then) =
      _$ServerCopyWithImpl<$Res, Server>;
  @useResult
  $Res call(
      {String id,
      String name,
      String hostname,
      String country,
      String countryCode,
      String city,
      double latitude,
      double longitude,
      int load,
      int capacity,
      ServerStatus status,
      List<String> protocols,
      bool isFavorite,
      int ping,
      double bandwidth});
}

/// @nodoc
class _$ServerCopyWithImpl<$Res, $Val extends Server>
    implements $ServerCopyWith<$Res> {
  _$ServerCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of Server
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? name = null,
    Object? hostname = null,
    Object? country = null,
    Object? countryCode = null,
    Object? city = null,
    Object? latitude = null,
    Object? longitude = null,
    Object? load = null,
    Object? capacity = null,
    Object? status = null,
    Object? protocols = null,
    Object? isFavorite = null,
    Object? ping = null,
    Object? bandwidth = null,
  }) {
    return _then(_value.copyWith(
      id: null == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
      name: null == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String,
      hostname: null == hostname
          ? _value.hostname
          : hostname // ignore: cast_nullable_to_non_nullable
              as String,
      country: null == country
          ? _value.country
          : country // ignore: cast_nullable_to_non_nullable
              as String,
      countryCode: null == countryCode
          ? _value.countryCode
          : countryCode // ignore: cast_nullable_to_non_nullable
              as String,
      city: null == city
          ? _value.city
          : city // ignore: cast_nullable_to_non_nullable
              as String,
      latitude: null == latitude
          ? _value.latitude
          : latitude // ignore: cast_nullable_to_non_nullable
              as double,
      longitude: null == longitude
          ? _value.longitude
          : longitude // ignore: cast_nullable_to_non_nullable
              as double,
      load: null == load
          ? _value.load
          : load // ignore: cast_nullable_to_non_nullable
              as int,
      capacity: null == capacity
          ? _value.capacity
          : capacity // ignore: cast_nullable_to_non_nullable
              as int,
      status: null == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as ServerStatus,
      protocols: null == protocols
          ? _value.protocols
          : protocols // ignore: cast_nullable_to_non_nullable
              as List<String>,
      isFavorite: null == isFavorite
          ? _value.isFavorite
          : isFavorite // ignore: cast_nullable_to_non_nullable
              as bool,
      ping: null == ping
          ? _value.ping
          : ping // ignore: cast_nullable_to_non_nullable
              as int,
      bandwidth: null == bandwidth
          ? _value.bandwidth
          : bandwidth // ignore: cast_nullable_to_non_nullable
              as double,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$ServerImplCopyWith<$Res> implements $ServerCopyWith<$Res> {
  factory _$$ServerImplCopyWith(
          _$ServerImpl value, $Res Function(_$ServerImpl) then) =
      __$$ServerImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String id,
      String name,
      String hostname,
      String country,
      String countryCode,
      String city,
      double latitude,
      double longitude,
      int load,
      int capacity,
      ServerStatus status,
      List<String> protocols,
      bool isFavorite,
      int ping,
      double bandwidth});
}

/// @nodoc
class __$$ServerImplCopyWithImpl<$Res>
    extends _$ServerCopyWithImpl<$Res, _$ServerImpl>
    implements _$$ServerImplCopyWith<$Res> {
  __$$ServerImplCopyWithImpl(
      _$ServerImpl _value, $Res Function(_$ServerImpl) _then)
      : super(_value, _then);

  /// Create a copy of Server
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? name = null,
    Object? hostname = null,
    Object? country = null,
    Object? countryCode = null,
    Object? city = null,
    Object? latitude = null,
    Object? longitude = null,
    Object? load = null,
    Object? capacity = null,
    Object? status = null,
    Object? protocols = null,
    Object? isFavorite = null,
    Object? ping = null,
    Object? bandwidth = null,
  }) {
    return _then(_$ServerImpl(
      id: null == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
      name: null == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String,
      hostname: null == hostname
          ? _value.hostname
          : hostname // ignore: cast_nullable_to_non_nullable
              as String,
      country: null == country
          ? _value.country
          : country // ignore: cast_nullable_to_non_nullable
              as String,
      countryCode: null == countryCode
          ? _value.countryCode
          : countryCode // ignore: cast_nullable_to_non_nullable
              as String,
      city: null == city
          ? _value.city
          : city // ignore: cast_nullable_to_non_nullable
              as String,
      latitude: null == latitude
          ? _value.latitude
          : latitude // ignore: cast_nullable_to_non_nullable
              as double,
      longitude: null == longitude
          ? _value.longitude
          : longitude // ignore: cast_nullable_to_non_nullable
              as double,
      load: null == load
          ? _value.load
          : load // ignore: cast_nullable_to_non_nullable
              as int,
      capacity: null == capacity
          ? _value.capacity
          : capacity // ignore: cast_nullable_to_non_nullable
              as int,
      status: null == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as ServerStatus,
      protocols: null == protocols
          ? _value._protocols
          : protocols // ignore: cast_nullable_to_non_nullable
              as List<String>,
      isFavorite: null == isFavorite
          ? _value.isFavorite
          : isFavorite // ignore: cast_nullable_to_non_nullable
              as bool,
      ping: null == ping
          ? _value.ping
          : ping // ignore: cast_nullable_to_non_nullable
              as int,
      bandwidth: null == bandwidth
          ? _value.bandwidth
          : bandwidth // ignore: cast_nullable_to_non_nullable
              as double,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$ServerImpl extends _Server {
  const _$ServerImpl(
      {required this.id,
      required this.name,
      required this.hostname,
      required this.country,
      required this.countryCode,
      required this.city,
      required this.latitude,
      required this.longitude,
      required this.load,
      required this.capacity,
      required this.status,
      required final List<String> protocols,
      required this.isFavorite,
      required this.ping,
      required this.bandwidth})
      : _protocols = protocols,
        super._();

  factory _$ServerImpl.fromJson(Map<String, dynamic> json) =>
      _$$ServerImplFromJson(json);

  @override
  final String id;
  @override
  final String name;
  @override
  final String hostname;
  @override
  final String country;
  @override
  final String countryCode;
  @override
  final String city;
  @override
  final double latitude;
  @override
  final double longitude;
  @override
  final int load;
  @override
  final int capacity;
  @override
  final ServerStatus status;
  final List<String> _protocols;
  @override
  List<String> get protocols {
    if (_protocols is EqualUnmodifiableListView) return _protocols;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_protocols);
  }

  @override
  final bool isFavorite;
  @override
  final int ping;
  @override
  final double bandwidth;

  @override
  String toString() {
    return 'Server(id: $id, name: $name, hostname: $hostname, country: $country, countryCode: $countryCode, city: $city, latitude: $latitude, longitude: $longitude, load: $load, capacity: $capacity, status: $status, protocols: $protocols, isFavorite: $isFavorite, ping: $ping, bandwidth: $bandwidth)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ServerImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.hostname, hostname) ||
                other.hostname == hostname) &&
            (identical(other.country, country) || other.country == country) &&
            (identical(other.countryCode, countryCode) ||
                other.countryCode == countryCode) &&
            (identical(other.city, city) || other.city == city) &&
            (identical(other.latitude, latitude) ||
                other.latitude == latitude) &&
            (identical(other.longitude, longitude) ||
                other.longitude == longitude) &&
            (identical(other.load, load) || other.load == load) &&
            (identical(other.capacity, capacity) ||
                other.capacity == capacity) &&
            (identical(other.status, status) || other.status == status) &&
            const DeepCollectionEquality()
                .equals(other._protocols, _protocols) &&
            (identical(other.isFavorite, isFavorite) ||
                other.isFavorite == isFavorite) &&
            (identical(other.ping, ping) || other.ping == ping) &&
            (identical(other.bandwidth, bandwidth) ||
                other.bandwidth == bandwidth));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      id,
      name,
      hostname,
      country,
      countryCode,
      city,
      latitude,
      longitude,
      load,
      capacity,
      status,
      const DeepCollectionEquality().hash(_protocols),
      isFavorite,
      ping,
      bandwidth);

  /// Create a copy of Server
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ServerImplCopyWith<_$ServerImpl> get copyWith =>
      __$$ServerImplCopyWithImpl<_$ServerImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$ServerImplToJson(
      this,
    );
  }
}

abstract class _Server extends Server {
  const factory _Server(
      {required final String id,
      required final String name,
      required final String hostname,
      required final String country,
      required final String countryCode,
      required final String city,
      required final double latitude,
      required final double longitude,
      required final int load,
      required final int capacity,
      required final ServerStatus status,
      required final List<String> protocols,
      required final bool isFavorite,
      required final int ping,
      required final double bandwidth}) = _$ServerImpl;
  const _Server._() : super._();

  factory _Server.fromJson(Map<String, dynamic> json) = _$ServerImpl.fromJson;

  @override
  String get id;
  @override
  String get name;
  @override
  String get hostname;
  @override
  String get country;
  @override
  String get countryCode;
  @override
  String get city;
  @override
  double get latitude;
  @override
  double get longitude;
  @override
  int get load;
  @override
  int get capacity;
  @override
  ServerStatus get status;
  @override
  List<String> get protocols;
  @override
  bool get isFavorite;
  @override
  int get ping;
  @override
  double get bandwidth;

  /// Create a copy of Server
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ServerImplCopyWith<_$ServerImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

ServerGroup _$ServerGroupFromJson(Map<String, dynamic> json) {
  return _ServerGroup.fromJson(json);
}

/// @nodoc
mixin _$ServerGroup {
  String get country => throw _privateConstructorUsedError;
  String get countryCode => throw _privateConstructorUsedError;
  List<Server> get servers => throw _privateConstructorUsedError;

  /// Serializes this ServerGroup to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of ServerGroup
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ServerGroupCopyWith<ServerGroup> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ServerGroupCopyWith<$Res> {
  factory $ServerGroupCopyWith(
          ServerGroup value, $Res Function(ServerGroup) then) =
      _$ServerGroupCopyWithImpl<$Res, ServerGroup>;
  @useResult
  $Res call({String country, String countryCode, List<Server> servers});
}

/// @nodoc
class _$ServerGroupCopyWithImpl<$Res, $Val extends ServerGroup>
    implements $ServerGroupCopyWith<$Res> {
  _$ServerGroupCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of ServerGroup
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? country = null,
    Object? countryCode = null,
    Object? servers = null,
  }) {
    return _then(_value.copyWith(
      country: null == country
          ? _value.country
          : country // ignore: cast_nullable_to_non_nullable
              as String,
      countryCode: null == countryCode
          ? _value.countryCode
          : countryCode // ignore: cast_nullable_to_non_nullable
              as String,
      servers: null == servers
          ? _value.servers
          : servers // ignore: cast_nullable_to_non_nullable
              as List<Server>,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$ServerGroupImplCopyWith<$Res>
    implements $ServerGroupCopyWith<$Res> {
  factory _$$ServerGroupImplCopyWith(
          _$ServerGroupImpl value, $Res Function(_$ServerGroupImpl) then) =
      __$$ServerGroupImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({String country, String countryCode, List<Server> servers});
}

/// @nodoc
class __$$ServerGroupImplCopyWithImpl<$Res>
    extends _$ServerGroupCopyWithImpl<$Res, _$ServerGroupImpl>
    implements _$$ServerGroupImplCopyWith<$Res> {
  __$$ServerGroupImplCopyWithImpl(
      _$ServerGroupImpl _value, $Res Function(_$ServerGroupImpl) _then)
      : super(_value, _then);

  /// Create a copy of ServerGroup
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? country = null,
    Object? countryCode = null,
    Object? servers = null,
  }) {
    return _then(_$ServerGroupImpl(
      country: null == country
          ? _value.country
          : country // ignore: cast_nullable_to_non_nullable
              as String,
      countryCode: null == countryCode
          ? _value.countryCode
          : countryCode // ignore: cast_nullable_to_non_nullable
              as String,
      servers: null == servers
          ? _value._servers
          : servers // ignore: cast_nullable_to_non_nullable
              as List<Server>,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$ServerGroupImpl implements _ServerGroup {
  const _$ServerGroupImpl(
      {required this.country,
      required this.countryCode,
      required final List<Server> servers})
      : _servers = servers;

  factory _$ServerGroupImpl.fromJson(Map<String, dynamic> json) =>
      _$$ServerGroupImplFromJson(json);

  @override
  final String country;
  @override
  final String countryCode;
  final List<Server> _servers;
  @override
  List<Server> get servers {
    if (_servers is EqualUnmodifiableListView) return _servers;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_servers);
  }

  @override
  String toString() {
    return 'ServerGroup(country: $country, countryCode: $countryCode, servers: $servers)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ServerGroupImpl &&
            (identical(other.country, country) || other.country == country) &&
            (identical(other.countryCode, countryCode) ||
                other.countryCode == countryCode) &&
            const DeepCollectionEquality().equals(other._servers, _servers));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, country, countryCode,
      const DeepCollectionEquality().hash(_servers));

  /// Create a copy of ServerGroup
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ServerGroupImplCopyWith<_$ServerGroupImpl> get copyWith =>
      __$$ServerGroupImplCopyWithImpl<_$ServerGroupImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$ServerGroupImplToJson(
      this,
    );
  }
}

abstract class _ServerGroup implements ServerGroup {
  const factory _ServerGroup(
      {required final String country,
      required final String countryCode,
      required final List<Server> servers}) = _$ServerGroupImpl;

  factory _ServerGroup.fromJson(Map<String, dynamic> json) =
      _$ServerGroupImpl.fromJson;

  @override
  String get country;
  @override
  String get countryCode;
  @override
  List<Server> get servers;

  /// Create a copy of ServerGroup
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ServerGroupImplCopyWith<_$ServerGroupImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
