import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/profile_repository.dart';
import '../entities/profile.dart';

class ListDevicesUseCase {
  final ProfileRepository _repository;

  ListDevicesUseCase(this._repository);

  Future<Either<Failure, List<Device>>> call() async {
    return await _repository.listDevices();
  }
}