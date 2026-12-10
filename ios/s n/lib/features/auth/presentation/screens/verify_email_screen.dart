import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../bloc/auth_bloc.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;

  const VerifyEmailScreen({
    super.key,
    required this.email,
  });

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  int _resendCountdown = 0;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _resendCountdown = 60;
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        setState(() {
          _resendCountdown--;
        });
      }
      return _resendCountdown > 0;
    });
  }

  void _onVerifyPressed() {
    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthBloc>().add(AuthVerifyEmail(
            code: _codeController.text.trim(),
          ));
    }
  }

  void _onResendPressed() {
    final neos = NeosTheme();
    if (_resendCountdown == 0) {
      _startCountdown();
      // TODO: Implement resend verification email
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Код отправлен повторно',
            style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.voidBlack),
          ),
          backgroundColor: neos.successGreen,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(neos.radiusLg),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return Scaffold(
      backgroundColor: neos.voidBlack,
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state.verificationStatus == VerificationStatus.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Email успешно верифицирован',
                  style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.voidBlack),
                ),
                backgroundColor: neos.successGreen,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(neos.radiusLg),
                ),
              ),
            );
            context.go('/home');
          } else if (state.error != null && state.verificationStatus == VerificationStatus.failure) {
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
                    _buildCodeField(neos),
                    const SizedBox(height: 24),
                    _buildVerifyButton(state, neos),
                    const SizedBox(height: 16),
                    _buildResendLink(neos),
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
            Icons.mark_email_read_rounded,
            size: 44,
            color: neos.voidBlack,
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'ВЕРИФИКАЦИЯ EMAIL',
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
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 15,
              color: neos.coldSilverMuted,
              height: 1.5,
            ),
            children: [
              const TextSpan(text: '6-значный код отправлен на '),
              TextSpan(
                text: widget.email,
                style: TextStyle(
                  color: neos.coldSilver,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'JetBrainsMono',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCodeField(NeosTheme neos) {
    return NeosPinField(
      length: 6,
      onCompleted: (code) {
        _codeController.text = code;
        _onVerifyPressed();
      },
      onChanged: (code) {
        _codeController.text = code;
      },
    );
  }

  Widget _buildVerifyButton(AuthState state, NeosTheme neos) {
    return NeosPrimaryButton(
      text: 'ПОДТВЕРДИТЬ',
      isLoading: state.verificationStatus == VerificationStatus.loading,
      onPressed: _onVerifyPressed,
      height: 56,
      borderRadius: 16,
    );
  }

  Widget _buildResendLink(NeosTheme neos) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'НЕ ПОЛУЧИЛИ КОД? ',
          style: TextStyle(
            color: neos.coldSilverMuted,
            fontSize: 14,
            fontFamily: 'SpaceGrotesk',
          ),
        ),
        TextButton(
          onPressed: _resendCountdown > 0 ? null : _onResendPressed,
          style: TextButton.styleFrom(
            foregroundColor: _resendCountdown > 0 ? neos.coldSilverMuted : neos.iceBlue,
            textStyle: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: Text(
            _resendCountdown > 0
                ? 'ПОВТОРНО ЧЕРЕЗ ${_resendCountdown.toString()}С'
                : 'ОТПРАВИТЬ СНОВА',
          ),
        ),
      ],
    );
  }
}