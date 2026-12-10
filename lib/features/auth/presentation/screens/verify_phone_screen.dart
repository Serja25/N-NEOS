import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_text_field.dart'
    show NeosPinField;
import '../bloc/auth_bloc.dart';

class VerifyPhoneScreen extends StatefulWidget {
  final String phone;

  const VerifyPhoneScreen({
    super.key,
    required this.phone,
  });

  @override
  State<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends State<VerifyPhoneScreen> {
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

  void _onVerifyPressed(String code) {
    if (code.length == 6) {
      context.read<AuthBloc>().add(AuthVerifyPhone(
            code: code,
          ));
    }
  }

  void _onResendPressed() {
    final neos = NeosTheme();
    if (_resendCountdown == 0) {
      _startCountdown();
      // TODO: Implement resend verification SMS
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'SMS код отправлен повторно',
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
                  'Телефон успешно верифицирован',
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 40),
                  _buildHeader(neos),
                  const SizedBox(height: 48),
                  _buildCodeField(state, neos),
                  const SizedBox(height: 24),
                  _buildResendLink(neos),
                ],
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
            Icons.phone_android_rounded,
            size: 44,
            color: neos.voidBlack,
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'ВЕРИФИКАЦИЯ ТЕЛЕФОНА',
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
                text: widget.phone,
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

  Widget _buildCodeField(AuthState state, NeosTheme neos) {
    return NeosPinField(
      length: 6,
      onCompleted: _onVerifyPressed,
      onChanged: (code) {},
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