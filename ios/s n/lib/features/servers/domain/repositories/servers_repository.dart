import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/server.dart';

abstract class ServersRepository {
  Future<Either<Failure, List<Server>>> getServers();
  Future<Either<Failure, List<ServerGroup>>> getServerGroups();
  Future<Either<Failure, Server>> getBestServer();
  Future<Either<Failure, void>> toggleFavorite(String serverId);
}