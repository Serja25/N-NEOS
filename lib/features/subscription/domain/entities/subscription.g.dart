// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'subscription.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$SubscriptionPlanImpl _$$SubscriptionPlanImplFromJson(
        Map<String, dynamic> json) =>
    _$SubscriptionPlanImpl(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      priceMonthly: (json['priceMonthly'] as num).toDouble(),
      priceYearly: (json['priceYearly'] as num).toDouble(),
      deviceLimit: (json['deviceLimit'] as num).toInt(),
      features:
          (json['features'] as List<dynamic>).map((e) => e as String).toList(),
      isPopular: json['isPopular'] as bool,
      sortOrder: (json['sortOrder'] as num).toInt(),
    );

Map<String, dynamic> _$$SubscriptionPlanImplToJson(
        _$SubscriptionPlanImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'description': instance.description,
      'priceMonthly': instance.priceMonthly,
      'priceYearly': instance.priceYearly,
      'deviceLimit': instance.deviceLimit,
      'features': instance.features,
      'isPopular': instance.isPopular,
      'sortOrder': instance.sortOrder,
    };

_$UserSubscriptionImpl _$$UserSubscriptionImplFromJson(
        Map<String, dynamic> json) =>
    _$UserSubscriptionImpl(
      id: json['id'] as String,
      userId: json['userId'] as String,
      planId: json['planId'] as String,
      plan: SubscriptionPlan.fromJson(json['plan'] as Map<String, dynamic>),
      status: $enumDecode(_$SubscriptionStatusEnumMap, json['status']),
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: json['endDate'] == null
          ? null
          : DateTime.parse(json['endDate'] as String),
      cancelledAt: json['cancelledAt'] == null
          ? null
          : DateTime.parse(json['cancelledAt'] as String),
      autoRenew: json['autoRenew'] as bool,
      paymentMethodId: json['paymentMethodId'] as String?,
      transactionId: json['transactionId'] as String?,
    );

Map<String, dynamic> _$$UserSubscriptionImplToJson(
        _$UserSubscriptionImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'userId': instance.userId,
      'planId': instance.planId,
      'plan': instance.plan,
      'status': _$SubscriptionStatusEnumMap[instance.status]!,
      'startDate': instance.startDate.toIso8601String(),
      'endDate': instance.endDate?.toIso8601String(),
      'cancelledAt': instance.cancelledAt?.toIso8601String(),
      'autoRenew': instance.autoRenew,
      'paymentMethodId': instance.paymentMethodId,
      'transactionId': instance.transactionId,
    };

const _$SubscriptionStatusEnumMap = {
  SubscriptionStatus.active: 'active',
  SubscriptionStatus.cancelled: 'cancelled',
  SubscriptionStatus.expired: 'expired',
  SubscriptionStatus.pastDue: 'past_due',
  SubscriptionStatus.trialing: 'trialing',
};

_$PromoCodeImpl _$$PromoCodeImplFromJson(Map<String, dynamic> json) =>
    _$PromoCodeImpl(
      code: json['code'] as String,
      description: json['description'] as String,
      type: $enumDecode(_$PromoTypeEnumMap, json['type']),
      value: (json['value'] as num).toDouble(),
      expiresAt: json['expiresAt'] == null
          ? null
          : DateTime.parse(json['expiresAt'] as String),
      usageLimit: (json['usageLimit'] as num?)?.toInt(),
      usedCount: (json['usedCount'] as num).toInt(),
      isValid: json['isValid'] as bool,
    );

Map<String, dynamic> _$$PromoCodeImplToJson(_$PromoCodeImpl instance) =>
    <String, dynamic>{
      'code': instance.code,
      'description': instance.description,
      'type': _$PromoTypeEnumMap[instance.type]!,
      'value': instance.value,
      'expiresAt': instance.expiresAt?.toIso8601String(),
      'usageLimit': instance.usageLimit,
      'usedCount': instance.usedCount,
      'isValid': instance.isValid,
    };

const _$PromoTypeEnumMap = {
  PromoType.percentage: 'percentage',
  PromoType.fixed: 'fixed',
  PromoType.trialDays: 'trial_days',
};
