import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/auth_repository.dart';
import '../entities/user.dart';

class UpdateProfileUseCase {
  final AuthRepository _repository;

  UpdateProfileUseCase(this._repository);

  Future<Either<Failure, User>> call({
    String? name,
    String? phone,
    String? avatarUrl,
  }) {
    return _repository.updateProfile(
      name: name,
      phone: phone,
      avatarUrl: avatarUrl,
    );
  }
}