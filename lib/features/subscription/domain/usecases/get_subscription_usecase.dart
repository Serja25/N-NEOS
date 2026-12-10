import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/subscription_repository.dart';
import '../entities/subscription.dart';

class GetSubscriptionUseCase {
  final SubscriptionRepository _repository;

  GetSubscriptionUseCase(this._repository);

  Future<Either<Failure, UserSubscription?>> call() async {
    return await _repository.getCurrentSubscription();
  }
}