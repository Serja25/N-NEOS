import 'package:freezed_annotation/freezed_annotation.dart';

part 'subscription.freezed.dart';
part 'subscription.g.dart';

@freezed
abstract class SubscriptionPlan with _$SubscriptionPlan {
  const factory SubscriptionPlan({
    required String id,
    required String name,
    required String description,
    required double priceMonthly,
    required double priceYearly,
    required int deviceLimit,
    required List<String> features,
    required bool isPopular,
    required int sortOrder,
  }) = _SubscriptionPlan;

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) =>
      _$SubscriptionPlanFromJson(json);
}

@freezed
abstract class UserSubscription with _$UserSubscription {
  const factory UserSubscription({
    required String id,
    required String userId,
    required String planId,
    required SubscriptionPlan plan,
    required SubscriptionStatus status,
    required DateTime startDate,
    required DateTime? endDate,
    required DateTime? cancelledAt,
    required bool autoRenew,
    required String? paymentMethodId,
    required String? transactionId,
  }) = _UserSubscription;

  factory UserSubscription.fromJson(Map<String, dynamic> json) =>
      _$UserSubscriptionFromJson(json);
}

enum SubscriptionStatus {
  @JsonValue('active')
  active,
  @JsonValue('cancelled')
  cancelled,
  @JsonValue('expired')
  expired,
  @JsonValue('past_due')
  pastDue,
  @JsonValue('trialing')
  trialing,
}

@freezed
abstract class PromoCode with _$PromoCode {
  const factory PromoCode({
    required String code,
    required String description,
    required PromoType type,
    required double value,
    required DateTime? expiresAt,
    required int? usageLimit,
    required int usedCount,
    required bool isValid,
  }) = _PromoCode;

  factory PromoCode.fromJson(Map<String, dynamic> json) =>
      _$PromoCodeFromJson(json);
}

enum PromoType {
  @JsonValue('percentage')
  percentage,
  @JsonValue('fixed')
  fixed,
  @JsonValue('trial_days')
  trialDays,
}