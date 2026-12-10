part of 'subscription_bloc.dart';

abstract class SubscriptionEvent extends Equatable {
  const SubscriptionEvent();

  @override
  List<Object?> get props => [];
}

class SubscriptionLoadPlans extends SubscriptionEvent {
  const SubscriptionLoadPlans();
}

class SubscriptionLoadCurrent extends SubscriptionEvent {
  const SubscriptionLoadCurrent();
}

class SubscriptionCreate extends SubscriptionEvent {
  final String planId;
  final String? promoCode;

  const SubscriptionCreate({
    required this.planId,
    this.promoCode,
  });

  @override
  List<Object?> get props => [planId, promoCode];
}

class SubscriptionValidatePromo extends SubscriptionEvent {
  final String code;

  const SubscriptionValidatePromo({required this.code});

  @override
  List<Object> get props => [code];
}

class SubscriptionClearPromo extends SubscriptionEvent {
  const SubscriptionClearPromo();
}