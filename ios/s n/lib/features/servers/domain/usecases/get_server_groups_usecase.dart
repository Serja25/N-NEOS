import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/servers_repository.dart';
import '../entities/server.dart';

class GetServerGroupsUseCase {
  final ServersRepository _repository;

  GetServerGroupsUseCase(this._repository);

  Future<Either<Failure, List<ServerGroup>>> call() async {
    return await _repository.getServerGroups();
  }
}