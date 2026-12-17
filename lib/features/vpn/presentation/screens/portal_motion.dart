import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';

class MotionPicker extends StatelessWidget {
  const MotionPicker({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: appearance,
    builder: (context, _, child) => _buildChoices(),
  );

  Widget _buildChoices() {
    const selectedFill = Color(0xff9adfff);
    const selectedInk = Color(0xff0a2432);
    Widget choices(
      List<(String, String)> labels,
      int selected,
      ValueChanged<int> pick,
    ) => Wrap(
      spacing: 8,
      children: [
        for (final (i, label) in labels.indexed)
          ChoiceChip(
            label: Text(tr(label.$1, label.$2)),
            selected: selected == i,
            selectedColor: selectedFill,
            checkmarkColor: selectedInk,
            showCheckmark: true,
            labelStyle: TextStyle(
              color: selected == i ? selectedInk : Colors.white,
            ),
            onSelected: (_) => pick(i),
          ),
      ],
    );
    final names = [
      tr('Чёрный', 'Black'),
      tr('Океан', 'Ocean'),
      tr('Слива', 'Plum'),
      tr('Хвоя', 'Pine'),
      tr('Вишня', 'Cherry'),
      tr('Графит', 'Graphite'),
      tr('Бронза', 'Bronze'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('Анимация портала', 'Portal animation')),
        choices(motions, portalMotion, (i) => changeAppearance(motion: i)),
        const SizedBox(height: 16),
        Text("${tr('Цвет фона', 'Background color')} · ${names[skyColor]}"),
        Wrap(
          children: [
            for (final (i, color) in skies.indexed)
              IconButton(
                tooltip: names[i],
                onPressed: () => changeAppearance(bg: i),
                icon: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: Border.all(
                      color: i == skyColor ? Colors.white : Colors.white30,
                      width: 2,
                    ),
                  ),
                  child: i == skyColor
                      ? const Icon(Icons.check, size: 18, color: Colors.white)
                      : null,
                ),
              ),
          ],
        ),
        Text(tr('Анимация фона', 'Background animation')),
        choices(backdrops, skyMotion, (i) => changeAppearance(sky: i)),
        const SizedBox(height: 20),
      ],
    );
  }
}

class PortalSky extends StatelessWidget {
  final Animation<double> clock;
  final Color a, b;
  const PortalSky(this.clock, this.a, this.b, {super.key});
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -.3),
          radius: .94,
          colors: [
            skies[skyColor],
            Color.lerp(skies[skyColor], Colors.black, .84)!,
          ],
        ),
      ),
      child: skyMotion == 1 || skyMotion == 2
          ? CustomPaint(painter: MotionArt(clock, skyMotion + 3, a, b))
          : null,
    ),
  );
}

class MotionArt extends CustomPainter {
  final Animation<double> clock;
  final int style;
  final Color a, b;
  MotionArt(this.clock, this.style, this.a, this.b) : super(repaint: clock);
  @override
  void paint(Canvas canvas, Size size) {
    const turn = 2 * math.pi;
    final phase = clock.value * turn;
    final brush = Paint()..strokeCap = StrokeCap.round;
    if (style == 4) {
      for (var i = 1; i <= 110; i++) {
        final depth = (i % 5 + 1) / 5;
        final pos = Offset(
          (i * .618034 + .016 * math.sin(phase + i)) % 1 * size.width,
          (i * .371 - clock.value) % 1 * size.height,
        );
        brush.color = (i.isEven ? a : b).withValues(
          alpha: .12 + depth * (.33 + .21 * math.cos(phase + i)),
        );
        canvas.drawCircle(pos, .4 + depth, brush);
      }
      return;
    }
    if (style == 5) {
      for (var i = 0; i < 3; i++) {
        final path = Path();
        final y = size.height * (.26 + i * .2);
        final amplitude = size.height * .17;
        path.moveTo(0, y);
        path.cubicTo(
          size.width * .38,
          y + amplitude * math.cos(phase + i),
          size.width * .72,
          y + amplitude * math.sin(phase + i),
          size.width,
          y,
        );
        path.lineTo(size.width, y + amplitude);
        path.lineTo(0, y + amplitude);
        path.close();
        brush.shader =
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                (i.isEven ? a : b).withValues(alpha: .21),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromLTWH(
                0,
                y - amplitude * .4,
                size.width,
                amplitude * 1.35,
              ),
            );
        canvas.drawPath(path, brush);
      }
      return;
    }
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 300);
    for (var i = 0; i < 3; i++) {
      final color = Color.lerp(a, b, i / 2)!;
      final path = Path();
      var head = Offset.zero;
      for (var j = 0; j <= 120; j++) {
        final u = j / 120;
        final angle = turn * (u + i / 3);
        if (style == 1) {
          head = Offset.fromDirection(
            angle * 1.5 + phase * 2 - i * turn / 6,
            52 + 87 * u,
          );
        } else if (style == 2) {
          head = Offset.fromDirection(
            angle,
            77 +
                i * 22 +
                10 * math.sin(angle * 5 + phase * 2 + i) +
                5 * math.cos(angle * 3 - phase),
          );
        } else {
          final tilt = angle + phase * 2;
          final rot = i * turn / 3 + phase;
          head =
              Offset.fromDirection(rot, 138 * math.cos(tilt)) +
              Offset.fromDirection(rot + turn / 4, 62 * math.sin(tilt));
        }
        if (j == 0) {
          path.moveTo(head.dx, head.dy);
        } else {
          path.lineTo(head.dx, head.dy);
        }
        if (style == 1 && j % 5 == 0) {
          brush
            ..style = PaintingStyle.fill
            ..color = color.withValues(alpha: .9);
          canvas.drawCircle(head, 1 + 2 * u, brush);
        }
      }
      brush
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = color.withValues(alpha: .12);
      canvas.drawPath(path, brush);
      brush
        ..strokeWidth = 1.3
        ..color = color.withValues(alpha: .8);
      canvas.drawPath(path, brush);
      if (style != 2) {
        brush
          ..style = PaintingStyle.fill
          ..color = color.withValues(alpha: .24);
        canvas.drawCircle(head, 9, brush);
        brush.color = Colors.white;
        canvas.drawCircle(head, 3.5, brush);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MotionArt old) =>
      clock != old.clock || style != old.style || a != old.a || b != old.b;
}
