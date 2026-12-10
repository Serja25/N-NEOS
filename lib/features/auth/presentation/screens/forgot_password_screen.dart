import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../bloc/auth_bloc.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _onSubmitPressed() {
    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthBloc>().add(AuthForgotPassword(
            email: _emailController.text.trim(),
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return Scaffold(
      backgroundColor: neos.voidBlack,
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state.passwordResetStatus == PasswordResetStatus.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Инструкции для сброса отправлены на email',
                  style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.voidBlack),
                ),
                backgroundColor: neos.successGreen,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(neos.radiusLg),
                ),
              ),
            );
            context.go('/login');
          } else if (state.error != null && state.passwordResetStatus == PasswordResetStatus.failure) {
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
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 40),
                    _buildHeader(neos),
                    const SizedBox(height: 48),
                    _buildEmailField(neos),
                    const SizedBox(height: 24),
                    _buildSubmitButton(state, neos),
                    const SizedBox(height: 24),
                    _buildBackToLogin(neos),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(NeosTheme neos) {
    return Column(
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            gradient: neos.gradientPurple,
            borderRadius: BorderRadius.circular(20),
            boxShadow: neos.glowPurple,
          ),
          child: Icon(
            Icons.lock_reset_rounded,
            size: 44,
            color: neos.voidBlack,
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'ВОССТАНОВЛЕНИЕ ДОСТУПА',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: neos.coldSilver,
            letterSpacing: 0.5,
            height: 1.2,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Text(
          'Введите email для получения ссылки сброса пароля',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 15,
            color: neos.coldSilverMuted,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildEmailField(NeosTheme neos) {
    return NeosTextField(
      controller: _emailController,
      label: 'EMAIL',
      hint: 'agent@neos.io',
      keyboardType: TextInputType.emailAddress,
      prefixIcon: const Icon(Icons.mail_outline_rounded),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Введите email адрес';
        }
        if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
          return 'Неверный формат email';
        }
        return null;
      },
    );
  }

  Widget _buildSubmitButton(AuthState state, NeosTheme neos) {
    return NeosPrimaryButton(
      text: 'ОТПРАВИТЬ ССЫЛКУ',
      isLoading: state.passwordResetStatus == PasswordResetStatus.loading,
      onPressed: _onSubmitPressed,
      height: 56,
      borderRadius: 16,
    );
  }

  Widget _buildBackToLogin(NeosTheme neos) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'ВСПОМНИЛИ ПАРОЛЬ? ',
          style: TextStyle(
            color: neos.coldSilverMuted,
            fontSize: 14,
            fontFamily: 'SpaceGrotesk',
          ),
        ),
        NeosTextButton(
          text: 'ВОЙТИ',
          onPressed: () => context.go('/login'),
          color: neos.iceBlue,
          fontSize: 14,
        ),
      ],
    );
  }
}