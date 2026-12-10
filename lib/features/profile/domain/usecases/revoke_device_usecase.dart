import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/profile_repository.dart';

class RevokeDeviceUseCase {
  final ProfileRepository _repository;

  RevokeDeviceUseCase(this._repository);

  Future<Either<Failure, void>> call(String deviceId) async {
    return await _repository.revokeDevice(deviceId);
  }
}