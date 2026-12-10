import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/servers_repository.dart';

class ToggleFavoriteUseCase {
  final ServersRepository _repository;

  ToggleFavoriteUseCase(this._repository);

  Future<Either<Failure, void>> call(String serverId) async {
    return await _repository.toggleFavorite(serverId);
  }
}