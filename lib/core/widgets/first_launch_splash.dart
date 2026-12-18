import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const _length = Duration(milliseconds: 1650);
const _ink = Color(0xff020805);
const _green = Color(0xff72fba0);

/// A layer over the initial route, not a route that can consume links.
class FirstLaunchSplash extends StatefulWidget {
  const FirstLaunchSplash({super.key, required this.child});
  final Widget child;

  @override
  State<FirstLaunchSplash> createState() => _FirstLaunchSplashState();
}

class _FirstLaunchSplashState extends State<FirstLaunchSplash> {
  late final Timer _timer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_length, () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: _visible,
          child: ExcludeSemantics(
            excluding: _visible,
            child: IgnorePointer(ignoring: _visible, child: widget.child),
          ),
        ),
        if (_visible)
          Positioned.fill(
            key: const Key('first-launch-splash'),
            child: reduceMotion
                ? const _MatrixIntro(progress: 1)
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: _length,
                    builder: (_, progress, _) => Opacity(
                      opacity: 1.0 - ((progress - .88) / .12).clamp(0, 1),
                      child: _MatrixIntro(progress: progress),
                    ),
                  ),
          ),
      ],
    );
  }
}

class _MatrixIntro extends StatelessWidget {
  const _MatrixIntro({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final reveal = Curves.easeOut.transform(
      ((progress - .34) / .36).clamp(0, 1).toDouble(),
    );
    // One subdued chromatic split, not a flickering warning or screen flash.
    final split = math.max(0.0, 1 - (progress - .43).abs() / .075);
    const wordmark = Text(
      'НЕОСЬ',
      maxLines: 1,
      style: TextStyle(
        color: Color(0xffddffe9),
        fontFamily: 'JetBrainsMono',
        fontSize: 44,
        fontWeight: FontWeight.w700,
        letterSpacing: 7,
      ),
    );
    return Material(
      color: _ink,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(painter: _CodeRain(progress, reveal)),
          ),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Opacity(
                    alwaysIncludeSemantics: true,
                    opacity: reveal,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            if (split > 0)
                              ExcludeSemantics(
                                child: Transform.translate(
                                  offset: Offset(-6 * split, 2 * split),
                                  child: Opacity(
                                    opacity: split * .48,
                                    child: Text(
                                      'НЕОСЬ',
                                      maxLines: 1,
                                      style: wordmark.style!.copyWith(
                                        color: const Color(0xffd84958),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            wordmark,
                          ],
                        ),
                        const SizedBox(height: 13),
                        Container(
                          width: 100,
                          height: 1,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                _green.withValues(alpha: 0),
                                _green.withValues(alpha: .8),
                                _green.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeRain extends CustomPainter {
  const _CodeRain(this.progress, this.reveal);
  final double progress;
  final double reveal;

  // Decorative glyphs only: no commands, prompts, IPs, or network activity.
  static const _symbols = '0101010011XFAE+:/';
  static const _line = 19.0;
  static const _column = 21.0;
  static final _characters = [
    for (final alpha in [.05, .09, .16, .25, .39, .58, .77])
      [
        for (final code in _symbols.runes)
          TextPainter(
            text: TextSpan(
              text: String.fromCharCode(code),
              style: TextStyle(
                color: _green.withValues(alpha: alpha),
                fontFamily: 'JetBrainsMono',
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout(),
      ],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final count = (size.width / _column).ceil();
    final travel = size.height + 16 * _line;
    final tint = 1 - .63 * reveal;
    final paint = Paint();
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var c = 0; c < count; c++) {
      final seed = (c * 337 + 137) % 991;
      final x = (c + .4) * _column;
      final head =
          (seed / 991 * travel + progress * (320 + seed % 310)) % travel;
      for (var j = 0; j < 11 + seed % 5; j++) {
        final y = head - j * _line;
        if (y < -_line || y > size.height) continue;
        final strength = (1 - j / 16) * tint;
        final band = (strength * (_characters.length - 1)).floor();
        final row = (y / _line).floor();
        final symbol = (seed + row * 17 + j * 7) % _symbols.length;
        _characters[band][symbol].paint(canvas, Offset(x, y));
      }
    }
    // A soft central vignette keeps the wordmark readable on every screen.
    final rect = Offset.zero & size;
    paint.shader = const RadialGradient(
      radius: .46,
      colors: [Color(0xe9020805), Color(0x00020805)],
    ).createShader(rect);
    canvas.drawRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CodeRain oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.reveal != reveal;
}
