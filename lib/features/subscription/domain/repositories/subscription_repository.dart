import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/subscription.dart';

abstract class SubscriptionRepository {
  Future<Either<Failure, List<SubscriptionPlan>>> getPlans();
  Future<Either<Failure, UserSubscription?>> getCurrentSubscription();
  Future<Either<Failure, UserSubscription>> createSubscription(String planId, {String? promoCode});
  Future<Either<Failure, PromoCode>> validatePromoCode(String code);
  Future<Either<Failure, void>> cancelSubscription();
  Future<Either<Failure, void>> updateAutoRenew(bool autoRenew);
}