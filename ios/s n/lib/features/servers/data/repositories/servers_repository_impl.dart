import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/errors/exceptions.dart';
import '../../domain/repositories/servers_repository.dart';
import '../../domain/entities/server.dart';
import '../datasources/servers_remote_datasource.dart';

class ServersRepositoryImpl implements ServersRepository {
  final ServersRemoteDataSource _remoteDataSource;

  ServersRepositoryImpl(this._remoteDataSource);

  @override
  Future<Either<Failure, List<Server>>> getServers() async {
    try {
      final servers = await _remoteDataSource.getServers();
      return Right(servers);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<ServerGroup>>> getServerGroups() async {
    try {
      final groups = await _remoteDataSource.getServerGroups();
      return Right(groups);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Server>> getBestServer() async {
    try {
      final server = await _remoteDataSource.getBestServer();
      return Right(server);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> toggleFavorite(String serverId) async {
    try {
      await _remoteDataSource.toggleFavorite(serverId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}