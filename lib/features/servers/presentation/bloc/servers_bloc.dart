import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../domain/usecases/get_servers_usecase.dart';
import '../../domain/usecases/get_server_groups_usecase.dart';
import '../../domain/usecases/get_best_server_usecase.dart';
import '../../domain/usecases/toggle_favorite_usecase.dart';
import '../../domain/entities/server.dart';

part 'servers_event.dart';
part 'servers_state.dart';

class ServersBloc extends Bloc<ServersEvent, ServersState> {
  final GetServersUseCase _getServersUseCase;
  final GetServerGroupsUseCase _getServerGroupsUseCase;
  final GetBestServerUseCase _getBestServerUseCase;
  final ToggleFavoriteUseCase _toggleFavoriteUseCase;

  ServersBloc({
    required this._getServersUseCase,
    required this._getServerGroupsUseCase,
    required this._getBestServerUseCase,
    required this._toggleFavoriteUseCase,
  }) : super(const ServersState.initial()) {
    on<ServersLoad>(_onLoad);
    on<ServersLoadGroups>(_onLoadGroups);
    on<ServersLoadBest>(_onLoadBest);
    on<ServersToggleFavorite>(_onToggleFavorite);
    on<ServersSearch>(_onSearch);
    on<ServersFilterCountry>(_onFilterCountry);
  }

  Future<void> _onLoad(
    ServersLoad event,
    Emitter<ServersState> emit,
  ) async {
    emit(state.copyWith(status: ServersStatus.loading));
    final result = await _getServersUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        status: ServersStatus.failure,
        error: failure.message,
      )),
      (servers) => emit(state.copyWith(
        status: ServersStatus.success,
        allServers: servers,
        filteredServers: servers,
      )),
    );
  }

  Future<void> _onLoadGroups(
    ServersLoadGroups event,
    Emitter<ServersState> emit,
  ) async {
    emit(state.copyWith(groupsStatus: GroupsStatus.loading));
    final result = await _getServerGroupsUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        groupsStatus: GroupsStatus.failure,
        error: failure.message,
      )),
      (groups) => emit(state.copyWith(
        groupsStatus: GroupsStatus.success,
        serverGroups: groups,
      )),
    );
  }

  Future<void> _onLoadBest(
    ServersLoadBest event,
    Emitter<ServersState> emit,
  ) async {
    emit(state.copyWith(bestServerStatus: BestServerStatus.loading));
    final result = await _getBestServerUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        bestServerStatus: BestServerStatus.failure,
        error: failure.message,
      )),
      (server) => emit(state.copyWith(
        bestServerStatus: BestServerStatus.success,
        bestServer: server,
      )),
    );
  }

  Future<void> _onToggleFavorite(
    ServersToggleFavorite event,
    Emitter<ServersState> emit,
  ) async {
    final result = await _toggleFavoriteUseCase(event.serverId);
    result.fold(
      (failure) => emit(state.copyWith(error: failure.message)),
      (_) {
        final updatedAll = state.allServers.map((s) {
          if (s.id == event.serverId) {
            return s.copyWith(isFavorite: !s.isFavorite);
          }
          return s;
        }).toList();
        final updatedFiltered = state.filteredServers.map((s) {
          if (s.id == event.serverId) {
            return s.copyWith(isFavorite: !s.isFavorite);
          }
          return s;
        }).toList();
        emit(state.copyWith(
          allServers: updatedAll,
          filteredServers: updatedFiltered,
        ));
      },
    );
  }

  Future<void> _onSearch(
    ServersSearch event,
    Emitter<ServersState> emit,
  ) async {
    final filtered = state.allServers.where((server) {
      final query = event.query.toLowerCase();
      return server.name.toLowerCase().contains(query) ||
          server.country.toLowerCase().contains(query) ||
          server.city.toLowerCase().contains(query);
    }).toList();
    emit(state.copyWith(filteredServers: filtered, searchQuery: event.query));
  }

  Future<void> _onFilterCountry(
    ServersFilterCountry event,
    Emitter<ServersState> emit,
  ) async {
    List<Server> filtered;
    if (event.countryCode == null) {
      filtered = state.allServers;
    } else {
      filtered = state.allServers.where((s) => s.countryCode == event.countryCode).toList();
    }
    // Apply search query if exists
    if (state.searchQuery.isNotEmpty) {
      filtered = filtered.where((server) {
        final query = state.searchQuery.toLowerCase();
        return server.name.toLowerCase().contains(query) ||
            server.country.toLowerCase().contains(query) ||
            server.city.toLowerCase().contains(query);
      }).toList();
    }
    emit(state.copyWith(
      filteredServers: filtered,
      selectedCountryCode: event.countryCode,
    ));
  }
}