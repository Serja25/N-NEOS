import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../bloc/auth_bloc.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String token;

  const ResetPasswordScreen({
    super.key,
    required this.token,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onSubmitPressed() {
    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthBloc>().add(AuthResetPassword(
            token: widget.token,
            newPassword: _passwordController.text,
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
                  'Пароль успешно изменен',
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
                    _buildPasswordField(neos),
                    const SizedBox(height: 16),
                    _buildConfirmPasswordField(neos),
                    const SizedBox(height: 24),
                    _buildSubmitButton(state, neos),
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
            Icons.lock_outline_rounded,
            size: 44,
            color: neos.voidBlack,
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'УСТАНОВКА НОВОГО ПАРОЛЯ',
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
          'Введите новый надежный пароль для вашей учетной записи',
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

  Widget _buildPasswordField(NeosTheme neos) {
    return NeosTextField(
      controller: _passwordController,
      label: 'НОВЫЙ ПАРОЛЬ',
      hint: 'Введите новый пароль',
      obscureText: _obscurePassword,
      prefixIcon: const Icon(Icons.lock_outline_rounded),
      suffixIcon: IconButton(
        icon: Icon(
          _obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          color: neos.coldSilverMuted,
        ),
        onPressed: () {
          setState(() {
            _obscurePassword = !_obscurePassword;
          });
        },
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Введите пароль';
        }
        if (value.length < 8) {
          return 'Пароль минимум 8 символов';
        }
        if (!RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)').hasMatch(value)) {
          return 'Требуются заглавные, строчные буквы и цифры';
        }
        return null;
      },
    );
  }

  Widget _buildConfirmPasswordField(NeosTheme neos) {
    return NeosTextField(
      controller: _confirmPasswordController,
      label: 'ПОДТВЕРДИТЕ ПАРОЛЬ',
      hint: 'Повторите новый пароль',
      obscureText: _obscureConfirmPassword,
      prefixIcon: const Icon(Icons.lock_outline_rounded),
      suffixIcon: IconButton(
        icon: Icon(
          _obscureConfirmPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          color: neos.coldSilverMuted,
        ),
        onPressed: () {
          setState(() {
            _obscureConfirmPassword = !_obscureConfirmPassword;
          });
        },
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Подтвердите пароль';
        }
        if (value != _passwordController.text) {
          return 'Пароли не совпадают';
        }
        return null;
      },
    );
  }

  Widget _buildSubmitButton(AuthState state, NeosTheme neos) {
    return NeosPrimaryButton(
      text: 'СОХРАНИТЬ ПАРОЛЬ',
      isLoading: state.passwordResetStatus == PasswordResetStatus.loading,
      onPressed: _onSubmitPressed,
      height: 56,
      borderRadius: 16,
    );
  }
}