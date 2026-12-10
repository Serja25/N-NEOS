import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../domain/usecases/get_plans_usecase.dart';
import '../../domain/usecases/get_subscription_usecase.dart';
import '../../domain/usecases/create_subscription_usecase.dart';
import '../../domain/usecases/validate_promo_usecase.dart';
import '../../domain/entities/subscription.dart';

part 'subscription_event.dart';
part 'subscription_state.dart';

class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {
  final GetPlansUseCase _getPlansUseCase;
  final GetSubscriptionUseCase _getSubscriptionUseCase;
  final CreateSubscriptionUseCase _createSubscriptionUseCase;
  final ValidatePromoUseCase _validatePromoUseCase;

  SubscriptionBloc({
    required this._getPlansUseCase,
    required this._getSubscriptionUseCase,
    required this._createSubscriptionUseCase,
    required this._validatePromoUseCase,
  }) : super(const SubscriptionState.initial()) {
    on<SubscriptionLoadPlans>(_onLoadPlans);
    on<SubscriptionLoadCurrent>(_onLoadCurrent);
    on<SubscriptionCreate>(_onCreate);
    on<SubscriptionValidatePromo>(_onValidatePromo);
    on<SubscriptionClearPromo>(_onClearPromo);
  }

  Future<void> _onLoadPlans(
    SubscriptionLoadPlans event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(plansStatus: PlansStatus.loading));
    final result = await _getPlansUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        plansStatus: PlansStatus.failure,
        error: failure.message,
      )),
      (plans) => emit(state.copyWith(
        plansStatus: PlansStatus.success,
        plans: plans,
      )),
    );
  }

  Future<void> _onLoadCurrent(
    SubscriptionLoadCurrent event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(currentStatus: CurrentStatus.loading));
    final result = await _getSubscriptionUseCase();
    result.fold(
      (failure) => emit(state.copyWith(
        currentStatus: CurrentStatus.failure,
        error: failure.message,
      )),
      (subscription) => emit(state.copyWith(
        currentStatus: CurrentStatus.success,
        currentSubscription: subscription,
      )),
    );
  }

  Future<void> _onCreate(
    SubscriptionCreate event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(createStatus: CreateStatus.loading, error: null));
    final result = await _createSubscriptionUseCase(event.planId, promoCode: event.promoCode);
    result.fold(
      (failure) => emit(state.copyWith(
        createStatus: CreateStatus.failure,
        error: failure.message,
      )),
      (subscription) => emit(state.copyWith(
        createStatus: CreateStatus.success,
        currentSubscription: subscription,
      )),
    );
  }

  Future<void> _onValidatePromo(
    SubscriptionValidatePromo event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(promoStatus: PromoStatus.loading, error: null));
    final result = await _validatePromoUseCase(event.code);
    result.fold(
      (failure) => emit(state.copyWith(
        promoStatus: PromoStatus.failure,
        error: failure.message,
      )),
      (promoCode) => emit(state.copyWith(
        promoStatus: PromoStatus.success,
        promoCode: promoCode,
      )),
    );
  }

  Future<void> _onClearPromo(
    SubscriptionClearPromo event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(promoCode: null, promoStatus: PromoStatus.initial));
  }
}