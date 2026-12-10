import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/auth_repository.dart';
import '../entities/user.dart';

class RegisterUseCase {
  final AuthRepository _repository;

  RegisterUseCase(this._repository);

  Future<Either<Failure, User>> call({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? promoCode,
  }) {
    return _repository.register(
      email: email,
      password: password,
      name: name,
      phone: phone,
      promoCode: promoCode,
    );
  }
}