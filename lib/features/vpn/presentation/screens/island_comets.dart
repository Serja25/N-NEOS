import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class IslandComets extends StatelessWidget {
  const IslandComets({
    super.key,
    required this.online,
    required this.first,
    required this.second,
  });
  final ValueListenable<bool> online;
  final Color first, second;
  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).top;
    if (inset < 54 ||
        MediaQuery.orientationOf(context) != Orientation.portrait ||
        MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: Center(
        heightFactor: 1,
        child: SizedBox(
          width: 184,
          height: inset + 10,
          child: RepaintBoundary(
            child: ValueListenableBuilder<bool>(
              valueListenable: online,
              builder: (_, ok, child) => TweenAnimationBuilder<double>(
                tween: Tween(end: ok ? 1 : 0),
                duration: const Duration(milliseconds: 1650),
                curve: Curves.easeInOut,
                builder: (_, amount, child) =>
                    CustomPaint(painter: _Orbit(amount, first, second)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Orbit extends CustomPainter {
  _Orbit(this.amount, this.first, this.second);
  final double amount;
  final Color first, second;
  static final orbit =
      (Path()
            ..moveTo(68, 0)
            ..arcTo(const Rect.fromLTWH(24, -22, 44, 44), 0, pi / 2, false)
            ..lineTo(-46, 22)
            ..arcTo(const Rect.fromLTWH(-68, -22, 44, 44), pi / 2, pi, false)
            ..lineTo(46, -22)
            ..arcTo(
              const Rect.fromLTWH(24, -22, 44, 44),
              -pi / 2,
              pi / 2,
              false,
            ))
          .computeMetrics()
          .first;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, (size.height - 10) / 2);
    final ink = Paint();
    final color = Color.lerp(second, first, amount)!;
    final length = sin(pi * amount) * .26;
    for (var j = 90; j > 0 && length > .0001; j--) {
      final k = 1 - j / 91;
      final offset = (amount - length * j / 90) % 1;
      final point = orbit.getTangentForOffset(offset * orbit.length)!.position;
      canvas.drawCircle(
        point,
        2.4 * k,
        ink..color = color.withValues(alpha: .77 * k * k),
      );
    }
    final head = orbit
        .getTangentForOffset((amount % 1) * orbit.length)!
        .position;
    canvas.drawCircle(
      head,
      9,
      ink
        ..color = color.withValues(alpha: .2)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(
      head,
      3.8,
      ink
        ..maskFilter = null
        ..color = color,
    );
    canvas.drawCircle(head, 1.8, ink..color = const Color(0xffffffff));
  }

  @override
  bool shouldRepaint(_Orbit oldDelegate) =>
      oldDelegate.amount != amount ||
      oldDelegate.first != first ||
      oldDelegate.second != second;
}
