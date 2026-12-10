import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../repositories/subscription_repository.dart';
import '../entities/subscription.dart';

class GetPlansUseCase {
  final SubscriptionRepository _repository;

  GetPlansUseCase(this._repository);

  Future<Either<Failure, List<SubscriptionPlan>>> call() async {
    return await _repository.getPlans();
  }
}