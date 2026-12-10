import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/auth_repository.dart';
import '../entities/user.dart';

class CheckAuthStatusUseCase {
  final AuthRepository _repository;

  CheckAuthStatusUseCase(this._repository);

  Future<Either<Failure, User?>> call() async {
    final isLoggedIn = await _repository.isLoggedIn();
    if (!isLoggedIn) {
      return const Right(null);
    }
    return _repository.refreshToken();
  }
}