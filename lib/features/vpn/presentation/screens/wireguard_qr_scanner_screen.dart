import 'package:neos/core/appearance.dart';

import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_wireguard_tunnel/flutter_wireguard_tunnel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/theme/app_theme.dart';

/// Scanner for WireGuard QR profiles issued by the НЕОСЬ admin panel.
class WireGuardQrScannerScreen extends StatefulWidget {
  final bool awg;
  const WireGuardQrScannerScreen({super.key, this.awg = false});

  @override
  State<WireGuardQrScannerScreen> createState() =>
      _WireGuardQrScannerScreenState();
}

class _WireGuardQrScannerScreenState extends State<WireGuardQrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    String? value;
    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue;
      if (rawValue != null && rawValue.trim().isNotEmpty) {
        value = rawValue;
        break;
      }
    }
    if (value == null || value.trim().isEmpty) return;

    try {
      if (!widget.awg) {
        WireGuardConfig.parse(value);
      }
      _handled = true;
      Navigator.of(context).pop(value.trim());
    } catch (_) {
      unawaited(_controller.stop());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Это не QR-код конфигурации WireGuard.',
                'Invalid WireGuard QR code.',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && !_handled) unawaited(_controller.start());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return Scaffold(
      backgroundColor: neos.voidBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          const _ScannerShade(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
              child: Column(
                children: [
                  Row(
                    children: [
                      _FrameButton(
                        icon: Icons.close_rounded,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      Text(
                        tr('НЕОСЬ  /  ВХОДНОЙ КАНАЛ', 'НЕОСЬ  /  INPUT'),
                        style: TextStyle(
                          color: neos.coldSilver,
                          fontFamily: 'JetBrainsMono',
                          fontSize: 10,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const _ScanFrame(),
                  const SizedBox(height: 32),
                  Text(
                    tr('СЧИТЫВАНИЕ ПРОФИЛЯ', 'SCAN PROFILE'),
                    style: TextStyle(
                      color: neos.coldSilver,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                      fontFamily: 'JetBrainsMono',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      widget.awg
                          ? 'Отсканируйте мобильный QR-код AmneziaWG из панели НЕОСЬ.'
                          : 'Наведите камеру на WireGuard QR-код,\nсозданный в панели администратора.',
                      widget.awg ? 'Scan your NEOS mobile AmneziaWG QR code.' : 'Point the camera at the WireGuard QR code from your administrator.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: neos.coldSilverMuted,
                      height: 1.5,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerShade extends StatelessWidget {
  const _ScannerShade();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.72),
            Colors.transparent,
            Colors.transparent,
            Colors.black.withValues(alpha: 0.82),
          ],
          stops: const [0, 0.28, 0.62, 1],
        ),
      ),
    ),
  );
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 272,
    height: 272,
    child: Stack(
      children: [
        for (final alignment in const [
          Alignment.topLeft,
          Alignment.topRight,
          Alignment.bottomLeft,
          Alignment.bottomRight,
        ])
          Align(
            alignment: alignment,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                border: Border(
                  top: alignment.y < 0
                      ? BorderSide(color: const Color(0xFFB36CFF), width: 2.5)
                      : BorderSide.none,
                  bottom: alignment.y > 0
                      ? BorderSide(color: const Color(0xFFB36CFF), width: 2.5)
                      : BorderSide.none,
                  left: alignment.x < 0
                      ? BorderSide(color: const Color(0xFFB36CFF), width: 2.5)
                      : BorderSide.none,
                  right: alignment.x > 0
                      ? BorderSide(color: const Color(0xFFB36CFF), width: 2.5)
                      : BorderSide.none,
                ),
              ),
            ),
          ),
        Center(
          child:
              Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF63DFFF).withValues(alpha: 0.72),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF63DFFF)
                              .withValues(alpha: 0.65),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                  )
                  .animate(
                    onPlay: (controller) => controller.repeat(reverse: true),
                  )
                  .moveY(begin: -100, end: 100, duration: 1800.ms),
        ),
      ],
    ),
  );
}

class _FrameButton extends StatelessWidget {
  const _FrameButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    icon: Icon(icon, color: const Color(0xFFE7E8F0)),
    style: IconButton.styleFrom(
      backgroundColor: Colors.black.withValues(alpha: 0.35),
      side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
    ),
  );
}
