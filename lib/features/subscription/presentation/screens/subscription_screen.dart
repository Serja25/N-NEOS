import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../domain/entities/subscription.dart';
import '../bloc/subscription_bloc.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final _promoController = TextEditingController();
  String? _selectedPlanId;

  @override
  void initState() {
    super.initState();
    context.read<SubscriptionBloc>().add(const SubscriptionLoadPlans());
    context.read<SubscriptionBloc>().add(const SubscriptionLoadCurrent());
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _onSubscribePressed(SubscriptionPlan plan) {
    if (_selectedPlanId == plan.id) {
      context.read<SubscriptionBloc>().add(SubscriptionCreate(
            planId: plan.id,
            promoCode: _promoController.text.trim().isEmpty ? null : _promoController.text.trim(),
          ));
    } else {
      setState(() {
        _selectedPlanId = plan.id;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return Scaffold(
      backgroundColor: neos.voidBlack,
      appBar: AppBar(
        title: Text(
          'ПОДПИСКА',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
      ),
      body: BlocConsumer<SubscriptionBloc, SubscriptionState>(
        listener: (context, state) {
          if (state.createStatus == CreateStatus.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Подписка успешно оформлена',
                  style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.voidBlack),
                ),
                backgroundColor: neos.successGreen,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(neos.radiusLg),
                ),
              ),
            );
          } else if (state.error != null && state.createStatus == CreateStatus.failure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.error!,
                  style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.coldSilver),
                ),
                backgroundColor: neos.graphite800,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(neos.radiusLg),
                  side: BorderSide(color: neos.signalRed.withValues(alpha: 0.3)),
                ),
              ),
            );
          }

          if (state.promoStatus == PromoStatus.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Промо-код применен: ${state.promoCode!.description}',
                  style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.voidBlack),
                ),
                backgroundColor: neos.successGreen,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(neos.radiusLg),
                ),
              ),
            );
          } else if (state.error != null && state.promoStatus == PromoStatus.failure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.error!,
                  style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.coldSilver),
                ),
                backgroundColor: neos.graphite800,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(neos.radiusLg),
                  side: BorderSide(color: neos.signalRed.withValues(alpha: 0.3)),
                ),
              ),
            );
          }
        },
        builder: (context, state) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildCurrentSubscription(state, neos),
                  const SizedBox(height: 24),
                  _buildPromoField(state, neos),
                  const SizedBox(height: 24),
                  _buildPlans(state, neos),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCurrentSubscription(SubscriptionState state, NeosTheme neos) {
    if (state.currentStatus == CurrentStatus.loading) {
      return Center(
        child: CircularProgressIndicator(
          color: neos.electricPurple,
          strokeWidth: 3,
        ),
      );
    }

    final subscription = state.currentSubscription;

    if (subscription == null) {
      return _buildNoSubscriptionCard(neos);
    }

    return _buildSubscriptionCard(subscription, state, neos);
  }

  Widget _buildNoSubscriptionCard(NeosTheme neos) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            neos.graphite900.withValues(alpha: 0.8),
            neos.graphite800.withValues(alpha: 0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(neos.radiusXl),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: neos.gradientPurple,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.subscriptions_outlined,
              size: 28,
              color: neos.voidBlack,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'НЕТ АКТИВНОЙ ПОДПИСКИ',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: neos.coldSilver,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Выберите план ниже для доступа к защищенной сети',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 14,
              color: neos.coldSilverMuted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionCard(
      UserSubscription subscription,
      SubscriptionState state,
      NeosTheme neos,
      ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            neos.graphite900.withValues(alpha: 0.9),
            neos.graphite800.withValues(alpha: 0.9),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(neos.radiusXl),
        border: Border.all(color: neos.electricPurple.withValues(alpha: 0.3), width: 1.5),
        boxShadow: neos.glowPurple,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: neos.gradientPurple,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.star_rounded,
                  color: neos.voidBlack,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subscription.plan.name,
                      style: TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: neos.coldSilver,
                      ),
                    ),
                    Text(
                      _getStatusText(subscription.status),
                      style: TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 13,
                        color: _getStatusColor(subscription.status, neos),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusChip(subscription.status, neos),
            ],
          ),
          const SizedBox(height: 16),
          if (subscription.endDate != null) ...[
            Row(
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 16,
                  color: neos.coldSilverMuted,
                ),
                const SizedBox(width: 8),
                Text(
                  'Продление: ${_formatDate(subscription.endDate!)}',
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 13,
                    color: neos.coldSilverDim,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Icon(
                Icons.devices_rounded,
                size: 16,
                color: neos.coldSilverMuted,
              ),
              const SizedBox(width: 8),
              Text(
                '${subscription.plan.deviceLimit} устройств',
                style: TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 13,
                  color: neos.coldSilverDim,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: subscription.autoRenew
                      ? neos.successGreen.withValues(alpha: 0.15)
                      : neos.coldSilverMuted.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(neos.radiusFull),
                ),
                child: Text(
                  subscription.autoRenew ? 'АВТОПРОДЛЕНИЕ ВКЛ' : 'АВТОПРОДЛЕНИЕ ВЫКЛ',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: subscription.autoRenew ? neos.successGreen : neos.coldSilverMuted,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPromoField(SubscriptionState state, NeosTheme neos) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            neos.graphite900.withValues(alpha: 0.8),
            neos.graphite800.withValues(alpha: 0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(neos.radiusXl),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ПРОМО-КОД',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: neos.coldSilver,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: NeosTextField(
                  controller: _promoController,
                  hint: 'Введите промо-код',
                  prefixIcon: const Icon(Icons.card_giftcard_outlined),
                ),
              ),
              const SizedBox(width: 12),
              NeosPrimaryButton(
                text: state.promoStatus == PromoStatus.loading ? '...' : 'ПРИМЕНИТЬ',
                isLoading: state.promoStatus == PromoStatus.loading,
                isFullWidth: false,
                onPressed: () {
                  if (_promoController.text.trim().isNotEmpty) {
                    context.read<SubscriptionBloc>().add(SubscriptionValidatePromo(
                          code: _promoController.text.trim(),
                        ));
                  }
                },
                height: 56,
                borderRadius: 16,
              ),
            ],
          ),
          if (state.promoCode != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: neos.successGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(neos.radiusLg),
                border: Border.all(color: neos.successGreen.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: neos.successGreen,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      state.promoCode!.description,
                      style: TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        color: neos.successGreen,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  NeosTextButton(
                    text: 'УБРАТЬ',
                    onPressed: () {
                      context.read<SubscriptionBloc>().add(const SubscriptionClearPromo());
                      _promoController.clear();
                    },
                    color: neos.signalRed,
                    fontSize: 12,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlans(SubscriptionState state, NeosTheme neos) {
    if (state.plansStatus == PlansStatus.loading) {
      return Center(
        child: CircularProgressIndicator(
          color: neos.electricPurple,
          strokeWidth: 3,
        ),
      );
    }

    if (state.plansStatus == PlansStatus.failure) {
      return Center(
        child: Column(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: neos.signalRed,
            ),
            const SizedBox(height: 16),
            Text(
              'ОШИБКА ЗАГРУЗКИ ПЛАНОВ',
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: neos.coldSilver,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              state.error ?? 'Неизвестная ошибка',
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 14,
                color: neos.coldSilverMuted,
              ),
            ),
            const SizedBox(height: 16),
            NeosSecondaryButton(
              text: 'ПОВТОРИТЬ',
              onPressed: () => context.read<SubscriptionBloc>().add(const SubscriptionLoadPlans()),
              isFullWidth: false,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ВЫБЕРИТЕ ПЛАН',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: neos.coldSilver,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 16),
        ...state.plans.map((plan) => _buildPlanCard(plan, state, neos)),
      ],
    );
  }

  Widget _buildPlanCard(SubscriptionPlan plan, SubscriptionState state, NeosTheme neos) {
    final isSelected = _selectedPlanId == plan.id;
    final isCurrentPlan = state.currentSubscription?.plan.id == plan.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(neos.radiusXl),
        border: Border.all(
          color: isSelected || isCurrentPlan
              ? (isCurrentPlan ? neos.iceBlue : neos.electricPurple)
              : Colors.white.withValues(alpha: 0.06),
          width: isSelected || isCurrentPlan ? 2 : 1,
        ),
        gradient: LinearGradient(
          colors: [
            neos.graphite900.withValues(alpha: 0.95),
            neos.graphite800.withValues(alpha: 0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (plan.isPopular)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: neos.gradientPurple,
                      borderRadius: BorderRadius.circular(neos.radiusFull),
                    ),
                    child: Text(
                      'ПОПУЛЯРНЫЙ',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        color: neos.voidBlack,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                if (isCurrentPlan)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: neos.gradientBlue,
                      borderRadius: BorderRadius.circular(neos.radiusFull),
                    ),
                    child: Text(
                      'ТЕКУЩИЙ',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        color: neos.voidBlack,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  plan.priceMonthly.toStringAsFixed(0),
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    color: neos.coldSilver,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '/мес',
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 16,
                      color: neos.coldSilverMuted,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '\$${plan.priceYearly.toStringAsFixed(0)}/год',
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 13,
                    color: neos.coldSilverMuted,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: neos.coldSilverMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              plan.name,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: neos.coldSilver,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              plan.description,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 14,
                color: neos.coldSilverDim,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: plan.features.map((feature) => _buildFeatureChip(feature, neos)).toList(),
            ),
            const SizedBox(height: 20),
            _buildPlanButton(
              isCurrentPlan: isCurrentPlan,
              isSelected: isSelected,
              isLoading: state.createStatus == CreateStatus.loading && _selectedPlanId == plan.id,
              onPressed: isCurrentPlan ? null : () => _onSubscribePressed(plan),
              neos: neos,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanButton({
    required bool isCurrentPlan,
    required bool isSelected,
    required bool isLoading,
    required VoidCallback? onPressed,
    required NeosTheme neos,
  }) {
    if (isCurrentPlan) {
      return NeosSecondaryButton(
        text: 'ТЕКУЩИЙ ПЛАН',
        isLoading: false,
        isFullWidth: true,
        onPressed: null,
      );
    }

    return NeosPrimaryButton(
      text: isSelected ? 'ОФОРМИТЬ ПОДПИСКУ' : 'ВЫБРАТЬ ПЛАН',
      isLoading: isLoading,
      isFullWidth: true,
      onPressed: onPressed,
      height: 56,
      borderRadius: 16,
    );
  }

  Widget _buildFeatureChip(String feature, NeosTheme neos) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: neos.graphite800,
        borderRadius: BorderRadius.circular(neos.radiusFull),
        border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_rounded,
            size: 13,
            color: neos.successGreen,
          ),
          const SizedBox(width: 6),
          Text(
            feature,
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              color: neos.coldSilverDim,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(SubscriptionStatus status, NeosTheme neos) {
    Color color;
    String label;

    switch (status) {
      case SubscriptionStatus.active:
        color = neos.successGreen;
        label = 'АКТИВНА';
        break;
      case SubscriptionStatus.trialing:
        color = neos.warningAmber;
        label = 'ПРОБНЫЙ ПЕРИОД';
        break;
      case SubscriptionStatus.pastDue:
        color = neos.warningAmber;
        label = 'ПРОСРОЧЕНО';
        break;
      case SubscriptionStatus.cancelled:
        color = neos.coldSilverMuted;
        label = 'ОТМЕНЕНА';
        break;
      case SubscriptionStatus.expired:
        color = neos.signalRed;
        label = 'ИСТЕКЛА';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(neos.radiusFull),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  String _getStatusText(SubscriptionStatus status) {
    switch (status) {
      case SubscriptionStatus.active:
        return 'Активная подписка';
      case SubscriptionStatus.trialing:
        return 'Пробный период';
      case SubscriptionStatus.pastDue:
        return 'Платеж просрочен';
      case SubscriptionStatus.cancelled:
        return 'Отменена';
      case SubscriptionStatus.expired:
        return 'Истекла';
    }
  }

  Color _getStatusColor(SubscriptionStatus status, NeosTheme neos) {
    switch (status) {
      case SubscriptionStatus.active:
        return neos.successGreen;
      case SubscriptionStatus.trialing:
        return neos.warningAmber;
      case SubscriptionStatus.pastDue:
        return neos.warningAmber;
      case SubscriptionStatus.cancelled:
        return neos.coldSilverMuted;
      case SubscriptionStatus.expired:
        return neos.signalRed;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }
}