import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../bloc/auth_bloc.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _promoCodeController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreeToTerms = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _promoCodeController.dispose();
    super.dispose();
  }

  void _onRegisterPressed() {
    final neos = NeosTheme();
    if (_formKey.currentState?.validate() ?? false) {
      if (!_agreeToTerms) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Необходимо согласиться с условиями',
              style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.voidBlack),
            ),
            backgroundColor: neos.signalRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(neos.radiusLg),
            ),
          ),
        );
        return;
      }
      context.read<AuthBloc>().add(AuthRegister(
            email: _emailController.text.trim(),
            password: _passwordController.text,
            name: _nameController.text.trim(),
            phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
            promoCode: _promoCodeController.text.trim().isEmpty ? null : _promoCodeController.text.trim(),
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
                    const SizedBox(height: 20),
                    _buildHeader(neos),
                    const SizedBox(height: 32),
                    _buildNameField(neos),
                    const SizedBox(height: 16),
                    _buildEmailField(neos),
                    const SizedBox(height: 16),
                    _buildPhoneField(neos),
                    const SizedBox(height: 16),
                    _buildPasswordField(neos),
                    const SizedBox(height: 16),
                    _buildConfirmPasswordField(neos),
                    const SizedBox(height: 16),
                    _buildPromoCodeField(neos),
                    const SizedBox(height: 16),
                    _buildTermsCheckbox(neos),
                    const SizedBox(height: 24),
                    _buildRegisterButton(state, neos),
                    const SizedBox(height: 24),
                    _buildLoginLink(neos),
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
          'НОВЫЙ АГЕНТ',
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
          'Создайте учетную запись для доступа к защищенной сети',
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

  Widget _buildNameField(NeosTheme neos) {
    return NeosTextField(
      controller: _nameController,
      label: 'ПОЛНОЕ ИМЯ',
      hint: 'Введите ваше имя',
      prefixIcon: const Icon(Icons.person_outline_rounded),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Введите имя';
        }
        if (value.trim().length < 2) {
          return 'Имя минимум 2 символа';
        }
        return null;
      },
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

  Widget _buildPhoneField(NeosTheme neos) {
    return NeosTextField(
      controller: _phoneController,
      label: 'ТЕЛЕФОН (ОПЦИОНАЛЬНО)',
      hint: '+7 (XXX) XXX-XX-XX',
      keyboardType: TextInputType.phone,
      prefixIcon: const Icon(Icons.phone_rounded),
      validator: (value) {
        if (value != null && value.isNotEmpty) {
          if (!RegExp(r'^\+?[\d\s\-\(\)]{10,}$').hasMatch(value)) {
            return 'Неверный формат телефона';
          }
        }
        return null;
      },
    );
  }

  Widget _buildPasswordField(NeosTheme neos) {
    return NeosTextField(
      controller: _passwordController,
      label: 'ПАРОЛЬ',
      hint: 'Создайте надежный пароль',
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
      hint: 'Повторите пароль',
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

  Widget _buildPromoCodeField(NeosTheme neos) {
    return NeosTextField(
      controller: _promoCodeController,
      label: 'ПРОМО-КОД (ОПЦИОНАЛЬНО)',
      hint: 'Введите промо-код',
      prefixIcon: const Icon(Icons.card_giftcard_outlined),
    );
  }

  Widget _buildTermsCheckbox(NeosTheme neos) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: _agreeToTerms,
          onChanged: (value) {
            setState(() {
              _agreeToTerms = value ?? false;
            });
          },
          activeColor: neos.electricPurple,
          checkColor: neos.voidBlack,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(neos.radiusSm),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  color: neos.coldSilverMuted,
                  fontSize: 13,
                  fontFamily: 'SpaceGrotesk',
                  height: 1.4,
                ),
                children: [
                  const TextSpan(text: 'Я соглашаюсь с '),
                  TextSpan(
                    text: 'Условиями использования',
                    style: TextStyle(
                      color: neos.electricPurple,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const TextSpan(text: ' и '),
                  TextSpan(
                    text: 'Политикой конфиденциальности',
                    style: TextStyle(
                      color: neos.electricPurple,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const TextSpan(text: ' НЕОСЬ'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterButton(AuthState state, NeosTheme neos) {
    return NeosPrimaryButton(
      text: 'СОЗДАТЬ АККАУНТ',
      isLoading: state.status == AuthStatus.loading,
      onPressed: _onRegisterPressed,
      height: 56,
      borderRadius: 16,
    );
  }

  Widget _buildLoginLink(NeosTheme neos) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'УЖЕ ЕСТЬ ДОСТУП? ',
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