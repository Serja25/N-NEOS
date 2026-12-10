import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/subscription_repository.dart';
import '../entities/subscription.dart';

class CreateSubscriptionUseCase {
  final SubscriptionRepository _repository;

  CreateSubscriptionUseCase(this._repository);

  Future<Either<Failure, UserSubscription>> call(
    String planId, {
    String? promoCode,
  }) async {
    return await _repository.createSubscription(planId, promoCode: promoCode);
  }
}