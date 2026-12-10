import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/auth_repository.dart';
import '../entities/user.dart';

class ListDevicesUseCase {
  final AuthRepository _repository;

  ListDevicesUseCase(this._repository);

  Future<Either<Failure, List<Device>>> call() {
    return _repository.listDevices();
  }
}