// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'server.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Server {

 String get id; String get name; String get hostname; String get country; String get countryCode; String get city; double get latitude; double get longitude; int get load; int get capacity; ServerStatus get status; List<String> get protocols; bool get isFavorite; int get ping; double get bandwidth;
/// Create a copy of Server
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ServerCopyWith<Server> get copyWith => _$ServerCopyWithImpl<Server>(this as Server, _$identity);

  /// Serializes this Server to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Server;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Server&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.hostname, _this.hostname) || other.hostname == _this.hostname)&&(identical(other.country, _this.country) || other.country == _this.country)&&(identical(other.countryCode, _this.countryCode) || other.countryCode == _this.countryCode)&&(identical(other.city, _this.city) || other.city == _this.city)&&(identical(other.latitude, _this.latitude) || other.latitude == _this.latitude)&&(identical(other.longitude, _this.longitude) || other.longitude == _this.longitude)&&(identical(other.load, _this.load) || other.load == _this.load)&&(identical(other.capacity, _this.capacity) || other.capacity == _this.capacity)&&(identical(other.status, _this.status) || other.status == _this.status)&&const DeepCollectionEquality().equals(other.protocols, _this.protocols)&&(identical(other.isFavorite, _this.isFavorite) || other.isFavorite == _this.isFavorite)&&(identical(other.ping, _this.ping) || other.ping == _this.ping)&&(identical(other.bandwidth, _this.bandwidth) || other.bandwidth == _this.bandwidth));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Server;
  return Object.hash(runtimeType,_this.id,_this.name,_this.hostname,_this.country,_this.countryCode,_this.city,_this.latitude,_this.longitude,_this.load,_this.capacity,_this.status,const DeepCollectionEquality().hash(_this.protocols),_this.isFavorite,_this.ping,_this.bandwidth);
}

@override
String toString() {
  final _this = this as Server;
  return 'Server(id: ${_this.id}, name: ${_this.name}, hostname: ${_this.hostname}, country: ${_this.country}, countryCode: ${_this.countryCode}, city: ${_this.city}, latitude: ${_this.latitude}, longitude: ${_this.longitude}, load: ${_this.load}, capacity: ${_this.capacity}, status: ${_this.status}, protocols: ${_this.protocols}, isFavorite: ${_this.isFavorite}, ping: ${_this.ping}, bandwidth: ${_this.bandwidth})';
}


}

/// @nodoc
abstract mixin class $ServerCopyWith<$Res>  {
  factory $ServerCopyWith(Server value, $Res Function(Server) _then) = _$ServerCopyWithImpl;
@useResult
$Res call({
 String id, String name, String hostname, String country, String countryCode, String city, double latitude, double longitude, int load, int capacity, ServerStatus status, List<String> protocols, bool isFavorite, int ping, double bandwidth
});




}
/// @nodoc
class _$ServerCopyWithImpl<$Res>
    implements $ServerCopyWith<$Res> {
  _$ServerCopyWithImpl(this._self, this._then);

  final Server _self;
  final $Res Function(Server) _then;

/// Create a copy of Server
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? hostname = null,Object? country = null,Object? countryCode = null,Object? city = null,Object? latitude = null,Object? longitude = null,Object? load = null,Object? capacity = null,Object? status = null,Object? protocols = null,Object? isFavorite = null,Object? ping = null,Object? bandwidth = null,}) {
  return _then(Server(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,hostname: null == hostname ? _self.hostname : hostname // ignore: cast_nullable_to_non_nullable
as String,country: null == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String,countryCode: null == countryCode ? _self.countryCode : countryCode // ignore: cast_nullable_to_non_nullable
as String,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,latitude: null == latitude ? _self.latitude : latitude // ignore: cast_nullable_to_non_nullable
as double,longitude: null == longitude ? _self.longitude : longitude // ignore: cast_nullable_to_non_nullable
as double,load: null == load ? _self.load : load // ignore: cast_nullable_to_non_nullable
as int,capacity: null == capacity ? _self.capacity : capacity // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ServerStatus,protocols: null == protocols ? _self.protocols : protocols // ignore: cast_nullable_to_non_nullable
as List<String>,isFavorite: null == isFavorite ? _self.isFavorite : isFavorite // ignore: cast_nullable_to_non_nullable
as bool,ping: null == ping ? _self.ping : ping // ignore: cast_nullable_to_non_nullable
as int,bandwidth: null == bandwidth ? _self.bandwidth : bandwidth // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [Server].
extension ServerPatterns on Server {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Server value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Server() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Server value)  $default,){
final _that = this;
switch (_that) {
case _Server():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Server value)?  $default,){
final _that = this;
switch (_that) {
case _Server() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String hostname,  String country,  String countryCode,  String city,  double latitude,  double longitude,  int load,  int capacity,  ServerStatus status,  List<String> protocols,  bool isFavorite,  int ping,  double bandwidth)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Server() when $default != null:
return $default(_that.id,_that.name,_that.hostname,_that.country,_that.countryCode,_that.city,_that.latitude,_that.longitude,_that.load,_that.capacity,_that.status,_that.protocols,_that.isFavorite,_that.ping,_that.bandwidth);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String hostname,  String country,  String countryCode,  String city,  double latitude,  double longitude,  int load,  int capacity,  ServerStatus status,  List<String> protocols,  bool isFavorite,  int ping,  double bandwidth)  $default,) {final _that = this;
switch (_that) {
case _Server():
return $default(_that.id,_that.name,_that.hostname,_that.country,_that.countryCode,_that.city,_that.latitude,_that.longitude,_that.load,_that.capacity,_that.status,_that.protocols,_that.isFavorite,_that.ping,_that.bandwidth);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String hostname,  String country,  String countryCode,  String city,  double latitude,  double longitude,  int load,  int capacity,  ServerStatus status,  List<String> protocols,  bool isFavorite,  int ping,  double bandwidth)?  $default,) {final _that = this;
switch (_that) {
case _Server() when $default != null:
return $default(_that.id,_that.name,_that.hostname,_that.country,_that.countryCode,_that.city,_that.latitude,_that.longitude,_that.load,_that.capacity,_that.status,_that.protocols,_that.isFavorite,_that.ping,_that.bandwidth);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Server extends Server {
  const _Server({required this.id, required this.name, required this.hostname, required this.country, required this.countryCode, required this.city, required this.latitude, required this.longitude, required this.load, required this.capacity, required this.status, required  List<String> protocols, required this.isFavorite, required this.ping, required this.bandwidth}): _protocols = protocols,super._();
  factory _Server.fromJson(Map<String, dynamic> json) => _$ServerFromJson(json);

@override final  String id;
@override final  String name;
@override final  String hostname;
@override final  String country;
@override final  String countryCode;
@override final  String city;
@override final  double latitude;
@override final  double longitude;
@override final  int load;
@override final  int capacity;
@override final  ServerStatus status;
 final  List<String> _protocols;
@override List<String> get protocols {
  if (_protocols is EqualUnmodifiableListView) return _protocols;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_protocols);
}

@override final  bool isFavorite;
@override final  int ping;
@override final  double bandwidth;

/// Create a copy of Server
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ServerCopyWith<_Server> get copyWith => __$ServerCopyWithImpl<_Server>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ServerToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Server&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.hostname, hostname) || other.hostname == hostname)&&(identical(other.country, country) || other.country == country)&&(identical(other.countryCode, countryCode) || other.countryCode == countryCode)&&(identical(other.city, city) || other.city == city)&&(identical(other.latitude, latitude) || other.latitude == latitude)&&(identical(other.longitude, longitude) || other.longitude == longitude)&&(identical(other.load, load) || other.load == load)&&(identical(other.capacity, capacity) || other.capacity == capacity)&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other.protocols, _protocols)&&(identical(other.isFavorite, isFavorite) || other.isFavorite == isFavorite)&&(identical(other.ping, ping) || other.ping == ping)&&(identical(other.bandwidth, bandwidth) || other.bandwidth == bandwidth));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,hostname,country,countryCode,city,latitude,longitude,load,capacity,status,const DeepCollectionEquality().hash(_protocols),isFavorite,ping,bandwidth);
}

@override
String toString() {
    return 'Server(id: $id, name: $name, hostname: $hostname, country: $country, countryCode: $countryCode, city: $city, latitude: $latitude, longitude: $longitude, load: $load, capacity: $capacity, status: $status, protocols: $protocols, isFavorite: $isFavorite, ping: $ping, bandwidth: $bandwidth)';
}


}

/// @nodoc
abstract mixin class _$ServerCopyWith<$Res> implements $ServerCopyWith<$Res> {
  factory _$ServerCopyWith(_Server value, $Res Function(_Server) _then) = __$ServerCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String hostname, String country, String countryCode, String city, double latitude, double longitude, int load, int capacity, ServerStatus status, List<String> protocols, bool isFavorite, int ping, double bandwidth
});




}
/// @nodoc
class __$ServerCopyWithImpl<$Res>
    implements _$ServerCopyWith<$Res> {
  __$ServerCopyWithImpl(this._self, this._then);

  final _Server _self;
  final $Res Function(_Server) _then;

/// Create a copy of Server
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? hostname = null,Object? country = null,Object? countryCode = null,Object? city = null,Object? latitude = null,Object? longitude = null,Object? load = null,Object? capacity = null,Object? status = null,Object? protocols = null,Object? isFavorite = null,Object? ping = null,Object? bandwidth = null,}) {
  return _then(_Server(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,hostname: null == hostname ? _self.hostname : hostname // ignore: cast_nullable_to_non_nullable
as String,country: null == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String,countryCode: null == countryCode ? _self.countryCode : countryCode // ignore: cast_nullable_to_non_nullable
as String,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,latitude: null == latitude ? _self.latitude : latitude // ignore: cast_nullable_to_non_nullable
as double,longitude: null == longitude ? _self.longitude : longitude // ignore: cast_nullable_to_non_nullable
as double,load: null == load ? _self.load : load // ignore: cast_nullable_to_non_nullable
as int,capacity: null == capacity ? _self.capacity : capacity // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ServerStatus,protocols: null == protocols ? _self._protocols : protocols // ignore: cast_nullable_to_non_nullable
as List<String>,isFavorite: null == isFavorite ? _self.isFavorite : isFavorite // ignore: cast_nullable_to_non_nullable
as bool,ping: null == ping ? _self.ping : ping // ignore: cast_nullable_to_non_nullable
as int,bandwidth: null == bandwidth ? _self.bandwidth : bandwidth // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$ServerGroup {

 String get country; String get countryCode; List<Server> get servers;
/// Create a copy of ServerGroup
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ServerGroupCopyWith<ServerGroup> get copyWith => _$ServerGroupCopyWithImpl<ServerGroup>(this as ServerGroup, _$identity);

  /// Serializes this ServerGroup to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ServerGroup;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ServerGroup&&(identical(other.country, _this.country) || other.country == _this.country)&&(identical(other.countryCode, _this.countryCode) || other.countryCode == _this.countryCode)&&const DeepCollectionEquality().equals(other.servers, _this.servers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ServerGroup;
  return Object.hash(runtimeType,_this.country,_this.countryCode,const DeepCollectionEquality().hash(_this.servers));
}

@override
String toString() {
  final _this = this as ServerGroup;
  return 'ServerGroup(country: ${_this.country}, countryCode: ${_this.countryCode}, servers: ${_this.servers})';
}


}

/// @nodoc
abstract mixin class $ServerGroupCopyWith<$Res>  {
  factory $ServerGroupCopyWith(ServerGroup value, $Res Function(ServerGroup) _then) = _$ServerGroupCopyWithImpl;
@useResult
$Res call({
 String country, String countryCode, List<Server> servers
});




}
/// @nodoc
class _$ServerGroupCopyWithImpl<$Res>
    implements $ServerGroupCopyWith<$Res> {
  _$ServerGroupCopyWithImpl(this._self, this._then);

  final ServerGroup _self;
  final $Res Function(ServerGroup) _then;

/// Create a copy of ServerGroup
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? country = null,Object? countryCode = null,Object? servers = null,}) {
  return _then(ServerGroup(
country: null == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String,countryCode: null == countryCode ? _self.countryCode : countryCode // ignore: cast_nullable_to_non_nullable
as String,servers: null == servers ? _self.servers : servers // ignore: cast_nullable_to_non_nullable
as List<Server>,
  ));
}

}


/// Adds pattern-matching-related methods to [ServerGroup].
extension ServerGroupPatterns on ServerGroup {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ServerGroup value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ServerGroup() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ServerGroup value)  $default,){
final _that = this;
switch (_that) {
case _ServerGroup():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ServerGroup value)?  $default,){
final _that = this;
switch (_that) {
case _ServerGroup() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String country,  String countryCode,  List<Server> servers)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ServerGroup() when $default != null:
return $default(_that.country,_that.countryCode,_that.servers);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String country,  String countryCode,  List<Server> servers)  $default,) {final _that = this;
switch (_that) {
case _ServerGroup():
return $default(_that.country,_that.countryCode,_that.servers);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String country,  String countryCode,  List<Server> servers)?  $default,) {final _that = this;
switch (_that) {
case _ServerGroup() when $default != null:
return $default(_that.country,_that.countryCode,_that.servers);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ServerGroup implements ServerGroup {
  const _ServerGroup({required this.country, required this.countryCode, required  List<Server> servers}): _servers = servers;
  factory _ServerGroup.fromJson(Map<String, dynamic> json) => _$ServerGroupFromJson(json);

@override final  String country;
@override final  String countryCode;
 final  List<Server> _servers;
@override List<Server> get servers {
  if (_servers is EqualUnmodifiableListView) return _servers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_servers);
}


/// Create a copy of ServerGroup
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ServerGroupCopyWith<_ServerGroup> get copyWith => __$ServerGroupCopyWithImpl<_ServerGroup>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ServerGroupToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ServerGroup&&(identical(other.country, country) || other.country == country)&&(identical(other.countryCode, countryCode) || other.countryCode == countryCode)&&const DeepCollectionEquality().equals(other.servers, _servers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,country,countryCode,const DeepCollectionEquality().hash(_servers));
}

@override
String toString() {
    return 'ServerGroup(country: $country, countryCode: $countryCode, servers: $servers)';
}


}

/// @nodoc
abstract mixin class _$ServerGroupCopyWith<$Res> implements $ServerGroupCopyWith<$Res> {
  factory _$ServerGroupCopyWith(_ServerGroup value, $Res Function(_ServerGroup) _then) = __$ServerGroupCopyWithImpl;
@override @useResult
$Res call({
 String country, String countryCode, List<Server> servers
});




}
/// @nodoc
class __$ServerGroupCopyWithImpl<$Res>
    implements _$ServerGroupCopyWith<$Res> {
  __$ServerGroupCopyWithImpl(this._self, this._then);

  final _ServerGroup _self;
  final $Res Function(_ServerGroup) _then;

/// Create a copy of ServerGroup
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? country = null,Object? countryCode = null,Object? servers = null,}) {
  return _then(_ServerGroup(
country: null == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String,countryCode: null == countryCode ? _self.countryCode : countryCode // ignore: cast_nullable_to_non_nullable
as String,servers: null == servers ? _self._servers : servers // ignore: cast_nullable_to_non_nullable
as List<Server>,
  ));
}


}

// dart format on
