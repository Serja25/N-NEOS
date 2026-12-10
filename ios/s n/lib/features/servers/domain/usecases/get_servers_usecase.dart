import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/servers_repository.dart';
import '../entities/server.dart';

class GetServersUseCase {
  final ServersRepository _repository;

  GetServersUseCase(this._repository);

  Future<Either<Failure, List<Server>>> call() async {
    return await _repository.getServers();
  }
}