part of 'servers_bloc.dart';

abstract class ServersEvent extends Equatable {
  const ServersEvent();

  @override
  List<Object?> get props => [];
}

class ServersLoad extends ServersEvent {
  const ServersLoad();
}

class ServersLoadGroups extends ServersEvent {
  const ServersLoadGroups();
}

class ServersLoadBest extends ServersEvent {
  const ServersLoadBest();
}

class ServersToggleFavorite extends ServersEvent {
  final String serverId;

  const ServersToggleFavorite({required this.serverId});

  @override
  List<Object> get props => [serverId];
}

class ServersSearch extends ServersEvent {
  final String query;

  const ServersSearch({required this.query});

  @override
  List<Object> get props => [query];
}

class ServersFilterCountry extends ServersEvent {
  final String? countryCode;

  const ServersFilterCountry({this.countryCode});

  @override
  List<Object?> get props => [countryCode];
}