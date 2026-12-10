import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/servers_repository.dart';
import '../entities/server.dart';

class GetBestServerUseCase {
  final ServersRepository _repository;

  GetBestServerUseCase(this._repository);

  Future<Either<Failure, Server>> call() async {
    return await _repository.getBestServer();
  }
}