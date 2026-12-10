import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/profile_repository.dart';
import '../entities/profile.dart';

class RegisterDeviceUseCase {
  final ProfileRepository _repository;

  RegisterDeviceUseCase(this._repository);

  Future<Either<Failure, Device>> call({
    required String name,
    required String platform,
    required String model,
    required String osVersion,
    required String appVersion,
    required String publicKey,
    String? privateKey,
    String? presharedKey,
  }) async {
    final request = RegisterDeviceRequest(
      name: name,
      platform: platform,
      model: model,
      osVersion: osVersion,
      appVersion: appVersion,
      publicKey: publicKey,
      privateKey: privateKey,
      presharedKey: presharedKey,
    );
    return await _repository.registerDevice(request);
  }
}