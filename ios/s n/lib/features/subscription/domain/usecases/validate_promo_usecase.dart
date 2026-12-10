import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/subscription_repository.dart';
import '../entities/subscription.dart';

class ValidatePromoUseCase {
  final SubscriptionRepository _repository;

  ValidatePromoUseCase(this._repository);

  Future<Either<Failure, PromoCode>> call(String code) async {
    return await _repository.validatePromoCode(code);
  }
}