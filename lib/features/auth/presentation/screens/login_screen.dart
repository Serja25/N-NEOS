import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../bloc/auth_bloc.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onLoginPressed() {
    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthBloc>().add(AuthLogin(
            email: _emailController.text.trim(),
            password: _passwordController.text,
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
          if (state.status == AuthStatus.authenticated) {
            context.go('/home');
          } else if (state.error != null && state.status == AuthStatus.unauthenticated) {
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
                    _buildEmailField(),
                    const SizedBox(height: 16),
                    _buildPasswordField(neos),
                    const SizedBox(height: 8),
                    _buildForgotPassword(neos),
                    const SizedBox(height: 24),
                    _buildLoginButton(state, neos),
                    const SizedBox(height: 24),
                    _buildRegisterLink(neos),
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
        // НЕОСЬ Logo/Icon
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            gradient: neos.gradientPurple,
            borderRadius: BorderRadius.circular(20),
            boxShadow: neos.glowPurple,
          ),
          child: Center(
            child: Text(
              'НЕОСЬ',
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: neos.voidBlack,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'ДОСТУП ВОССТАНОВЛЕН',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: neos.coldSilver,
            letterSpacing: 0.5,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Введите учетные данные для входа в систему',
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

  Widget _buildEmailField() {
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

  Widget _buildPasswordField(NeosTheme neos) {
    return NeosTextField(
      controller: _passwordController,
      label: 'ПАРОЛЬ',
      hint: 'Введите пароль',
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
        return null;
      },
    );
  }

  Widget _buildForgotPassword(NeosTheme neos) {
    return Align(
      alignment: Alignment.centerRight,
      child: NeosTextButton(
        text: 'ЗАБЫЛИ ПАРОЛЬ?',
        onPressed: () => context.go('/forgot-password'),
        color: neos.electricPurple,
        fontSize: 12,
      ),
    );
  }

  Widget _buildLoginButton(AuthState state, NeosTheme neos) {
    return NeosPrimaryButton(
      text: 'ВОЙТИ В СИСТЕМУ',
      isLoading: state.status == AuthStatus.loading,
      onPressed: _onLoginPressed,
      height: 56,
      borderRadius: 16,
    );
  }

  Widget _buildRegisterLink(NeosTheme neos) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'НЕТ ДОСТУПА? ',
          style: TextStyle(
            color: neos.coldSilverMuted,
            fontSize: 14,
            fontFamily: 'SpaceGrotesk',
          ),
        ),
        NeosTextButton(
          text: 'РЕГИСТРАЦИЯ',
          onPressed: () => context.go('/register'),
          color: neos.iceBlue,
          fontSize: 14,
        ),
      ],
    );
  }
}