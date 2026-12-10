part of 'subscription_bloc.dart';

enum PlansStatus {
  initial,
  loading,
  success,
  failure,
}

enum CurrentStatus {
  initial,
  loading,
  success,
  failure,
}

enum CreateStatus {
  initial,
  loading,
  success,
  failure,
}

enum PromoStatus {
  initial,
  loading,
  success,
  failure,
}

class SubscriptionState extends Equatable {
  final PlansStatus plansStatus;
  final CurrentStatus currentStatus;
  final CreateStatus createStatus;
  final PromoStatus promoStatus;
  final List<SubscriptionPlan> plans;
  final UserSubscription? currentSubscription;
  final PromoCode? promoCode;
  final String? error;

  const SubscriptionState({
    this.plansStatus = PlansStatus.initial,
    this.currentStatus = CurrentStatus.initial,
    this.createStatus = CreateStatus.initial,
    this.promoStatus = PromoStatus.initial,
    this.plans = const [],
    this.currentSubscription,
    this.promoCode,
    this.error,
  });

  const SubscriptionState.initial()
      : plansStatus = PlansStatus.initial,
        currentStatus = CurrentStatus.initial,
        createStatus = CreateStatus.initial,
        promoStatus = PromoStatus.initial,
        plans = const [],
        currentSubscription = null,
        promoCode = null,
        error = null;

  SubscriptionState copyWith({
    PlansStatus? plansStatus,
    CurrentStatus? currentStatus,
    CreateStatus? createStatus,
    PromoStatus? promoStatus,
    List<SubscriptionPlan>? plans,
    UserSubscription? currentSubscription,
    PromoCode? promoCode,
    String? error,
  }) {
    return SubscriptionState(
      plansStatus: plansStatus ?? this.plansStatus,
      currentStatus: currentStatus ?? this.currentStatus,
      createStatus: createStatus ?? this.createStatus,
      promoStatus: promoStatus ?? this.promoStatus,
      plans: plans ?? this.plans,
      currentSubscription: currentSubscription ?? this.currentSubscription,
      promoCode: promoCode ?? this.promoCode,
      error: error ?? this.error,
    );
  }

  @override
  List<Object?> get props => [
        plansStatus,
        currentStatus,
        createStatus,
        promoStatus,
        plans,
        currentSubscription,
        promoCode,
        error,
      ];
}