part of 'servers_bloc.dart';

enum ServersStatus {
  initial,
  loading,
  success,
  failure,
}

enum GroupsStatus {
  initial,
  loading,
  success,
  failure,
}

enum BestServerStatus {
  initial,
  loading,
  success,
  failure,
}

class ServersState extends Equatable {
  final ServersStatus status;
  final GroupsStatus groupsStatus;
  final BestServerStatus bestServerStatus;
  final List<Server> allServers;
  final List<Server> filteredServers;
  final List<ServerGroup> serverGroups;
  final Server? bestServer;
  final String searchQuery;
  final String? selectedCountryCode;
  final String? error;

  const ServersState({
    this.status = ServersStatus.initial,
    this.groupsStatus = GroupsStatus.initial,
    this.bestServerStatus = BestServerStatus.initial,
    this.allServers = const [],
    this.filteredServers = const [],
    this.serverGroups = const [],
    this.bestServer,
    this.searchQuery = '',
    this.selectedCountryCode,
    this.error,
  });

  const ServersState.initial()
      : status = ServersStatus.initial,
        groupsStatus = GroupsStatus.initial,
        bestServerStatus = BestServerStatus.initial,
        allServers = const [],
        filteredServers = const [],
        serverGroups = const [],
        bestServer = null,
        searchQuery = '',
        selectedCountryCode = null,
        error = null;

  ServersState copyWith({
    ServersStatus? status,
    GroupsStatus? groupsStatus,
    BestServerStatus? bestServerStatus,
    List<Server>? allServers,
    List<Server>? filteredServers,
    List<ServerGroup>? serverGroups,
    Server? bestServer,
    String? searchQuery,
    String? selectedCountryCode,
    String? error,
  }) {
    return ServersState(
      status: status ?? this.status,
      groupsStatus: groupsStatus ?? this.groupsStatus,
      bestServerStatus: bestServerStatus ?? this.bestServerStatus,
      allServers: allServers ?? this.allServers,
      filteredServers: filteredServers ?? this.filteredServers,
      serverGroups: serverGroups ?? this.serverGroups,
      bestServer: bestServer ?? this.bestServer,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCountryCode: selectedCountryCode ?? this.selectedCountryCode,
      error: error ?? this.error,
    );
  }

  @override
  List<Object?> get props => [
        status,
        groupsStatus,
        bestServerStatus,
        allServers,
        filteredServers,
        serverGroups,
        bestServer,
        searchQuery,
        selectedCountryCode,
        error,
      ];
}