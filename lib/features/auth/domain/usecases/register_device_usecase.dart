import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/auth_repository.dart';

class RegisterDeviceUseCase {
  final AuthRepository _repository;

  RegisterDeviceUseCase(this._repository);

  Future<Either<Failure, void>> call({
    required String name,
    required String platform,
    required String model,
    required String osVersion,
    required String appVersion,
    required String publicKey,
    required String privateKey,
    String? presharedKey,
  }) {
    return _repository.registerDevice(
      name: name,
      platform: platform,
      model: model,
      osVersion: osVersion,
      appVersion: appVersion,
      publicKey: publicKey,
      privateKey: privateKey,
      presharedKey: presharedKey,
    );
  }
}