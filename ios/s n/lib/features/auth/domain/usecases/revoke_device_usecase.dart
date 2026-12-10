import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/auth_repository.dart';

class RevokeDeviceUseCase {
  final AuthRepository _repository;

  RevokeDeviceUseCase(this._repository);

  Future<Either<Failure, void>> call(String deviceId) {
    return _repository.revokeDevice(deviceId);
  }
}