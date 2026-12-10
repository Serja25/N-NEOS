import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/profile_repository.dart';
import '../entities/profile.dart';

class UpdateProfileUseCase {
  final ProfileRepository _repository;

  UpdateProfileUseCase(this._repository);

  Future<Either<Failure, UserProfile>> call({
    String? name,
    String? phone,
    String? avatarUrl,
  }) async {
    final request = UpdateProfileRequest(
      name: name,
      phone: phone,
      avatarUrl: avatarUrl,
    );
    return await _repository.updateProfile(request);
  }
}