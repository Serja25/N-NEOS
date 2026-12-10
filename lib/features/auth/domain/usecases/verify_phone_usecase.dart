import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/auth_repository.dart';

class VerifyPhoneUseCase {
  final AuthRepository _repository;

  VerifyPhoneUseCase(this._repository);

  Future<Either<Failure, void>> call(String code) {
    return _repository.verifyPhone(code);
  }
}