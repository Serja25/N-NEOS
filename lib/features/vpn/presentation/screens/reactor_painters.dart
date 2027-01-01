import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:neos/core/theme/app_theme.dart';

import '../../data/vpn_service.dart';

// MARK: - Scanline Painter (Digital Noise Background)

class ScanlinePainter extends CustomPainter {
  final Animation<double>? _animation;
  final double _progress;
  double get progress => _animation?.value ?? _progress;
  ScanlinePainter(this._progress) : _animation = null;
  ScanlinePainter.live(Animation<double> animation)
    : _animation = animation,
      _progress = 0,
      super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.015)
      ..strokeWidth = 1;

    final lineCount = (size.height / 3).floor();
    if (lineCount == 0) return;
    final offset = (progress * 3) % 3 * (size.height / lineCount);

    for (int i = 0; i < lineCount; i++) {
      final y = (i * size.height / lineCount + offset) % size.height;
      final opacity = 0.01 + 0.02 * math.sin(i * 0.5 + progress * 4 * math.pi);
      paint.color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0));
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Horizontal glitch lines
    for (int i = 0; i < 3; i++) {
      final y =
          (progress * size.height * 0.7 + i * size.height / 3) % size.height;
      paint.color = NeosTheme.sIceBlue.withValues(alpha: 0.03);
      paint.strokeWidth = 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// MARK: - Particle Painter (Data Particles)

class ParticlePainter extends CustomPainter {
  final Animation<double>? _animation;
  final double _progress;
  double get progress => _animation?.value ?? _progress;
  ParticlePainter(this._progress) : _animation = null;
  ParticlePainter.live(Animation<double> animation)
    : _animation = animation,
      _progress = 0,
      super(repaint: animation);

  static final _dots = _generateDots();
  static List<(double, double, double, double, double, bool)> _generateDots() {
    final random = math.Random(42);
    return List.generate(
      80,
      (_) => (
        random.nextDouble(),
        random.nextDouble(),
        0.1 + random.nextDouble() * 0.3,
        1 + random.nextDouble() * 2,
        0.05 + random.nextDouble() * 0.15,
        random.nextBool(),
      ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint();
    final phase = progress;
    for (final (x, y, speed, radius, alpha, blue) in _dots) {
      paint.color = (blue ? NeosTheme.sIceBlue : NeosTheme.sElectricPurple)
          .withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(x * size.width, ((y - phase * speed) % 1) * size.height),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(ParticlePainter oldDelegate) => true;
}

class PortalDots extends CustomPainter {
  final Animation<double> spin, pulse;
  final Color color;
  PortalDots(this.spin, this.pulse, this.color)
    : super(repaint: Listenable.merge([spin, pulse]));

  @override
  void paint(Canvas canvas, Size size) {
    final intensity = pulse.value;
    if (intensity == 0) return;
    final core = Paint()..color = color.withValues(alpha: .9 * intensity);
    final glow = Paint()
      ..color = color.withValues(alpha: .7 * intensity)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final center = size.center(Offset.zero);
    final phase = spin.value * math.pi;
    for (int i = 0; i < 12; i++) {
      final radius = 58 + 18 * math.sin(phase * 2 + i * .5);
      final point =
          center + Offset.fromDirection(i * math.pi / 6 + 1.5 * phase, radius);
      canvas.drawCircle(point, 5.5, glow);
      canvas.drawCircle(point, 2.5, core);
    }
  }

  @override
  bool shouldRepaint(PortalDots old) =>
      spin != old.spin || pulse != old.pulse || color != old.color;
}

// MARK: - Orbit Segment Painter

class OrbitSegmentPainter extends CustomPainter {
  final Color color;
  final double progress;
  final int segmentCount;

  OrbitSegmentPainter({
    required this.color,
    required this.progress,
    required this.segmentCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.4)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final segmentAngle = 2 * math.pi / segmentCount;
    final activeSegments = (progress * segmentCount).floor() + 2;

    for (int i = 0; i < activeSegments && i < segmentCount; i++) {
      final startAngle = i * segmentAngle + progress * 2 * math.pi;
      final sweepAngle = segmentAngle * 0.6;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// MARK: - Inner Ring Painter

class InnerRingPainter extends CustomPainter {
  final Color color;
  final double progress;

  InnerRingPainter({required this.color, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Rotating triangles
    final paint = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < 6; i++) {
      final angle = i * math.pi / 3 + progress * 2 * math.pi;
      final innerRadius = radius * 0.3;
      final outerRadius = radius * 0.9;

      final path = Path();
      path.moveTo(
        center.dx + innerRadius * math.cos(angle),
        center.dy + innerRadius * math.sin(angle),
      );
      path.lineTo(
        center.dx + outerRadius * math.cos(angle + 0.15),
        center.dy + outerRadius * math.sin(angle + 0.15),
      );
      path.lineTo(
        center.dx + outerRadius * math.cos(angle - 0.15),
        center.dy + outerRadius * math.sin(angle - 0.15),
      );
      path.close();

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// MARK: - Holographic Map Painter

class HolographicMapPainter extends CustomPainter {
  final Animation<double> reactorAnimation;
  final Animation<double> pulseAnimation;
  final bool isOnline;
  final List<VPNServer> servers;
  final VPNServer? currentServer;

  HolographicMapPainter({
    required this.reactorAnimation,
    required this.pulseAnimation,
    required this.isOnline,
    required this.servers,
    required this.currentServer,
  }) : super(repaint: Listenable.merge([reactorAnimation, pulseAnimation]));

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final centerY = size.height / 2;
    final mapRadius = math.min(size.width, size.height) * 0.42;

    // Мировая сетка (меридианы и параллели)
    _drawWorldGrid(canvas, size, centerX, centerY, mapRadius);

    // Континенты (упрощённые силуэты)
    _drawContinents(canvas, size, centerX, centerY, mapRadius);

    // Серверы
    _drawServers(canvas, size, centerX, centerY, mapRadius);

    // Линии соединения к текущему серверу
    if (isOnline && currentServer != null) {
      _drawConnectionLines(canvas, size, centerX, centerY, mapRadius);
    }

    // Импульсы данных
    _drawDataPulses(canvas, size, centerX, centerY, mapRadius);

    // HUD элементы
    _drawHUD(canvas, size);
  }

  void _drawWorldGrid(
    Canvas canvas,
    Size size,
    double cx,
    double cy,
    double radius,
  ) {
    final paint = Paint()
      ..color = NeosTheme.sIceBlue.withValues(alpha: 0.08)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    // Мердианы
    for (int i = 0; i < 12; i++) {
      final angle = i * math.pi / 6;
      final x1 = cx + radius * math.cos(angle);
      final y1 = cy + radius * math.sin(angle);
      final x2 = cx - radius * math.cos(angle);
      final y2 = cy - radius * math.sin(angle);
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    }

    // Параллели
    for (int i = 1; i < 5; i++) {
      final r = radius * i / 5;
      canvas.drawCircle(Offset(cx, cy), r, paint);
    }

    // Экватор
    final equatorPaint = Paint()
      ..color = NeosTheme.sIceBlue.withValues(alpha: 0.2)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(Offset(cx, cy), radius * 0.5, equatorPaint);
  }

  void _drawContinents(
    Canvas canvas,
    Size size,
    double cx,
    double cy,
    double radius,
  ) {
    final paint = Paint()
      ..color = NeosTheme.sIceBlue.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;

    // Упрощённые контуры континентов (прямоугольники/эллипсы)
    final continents = [
      // Северная Америка
      Rect.fromCenter(
        center: Offset(cx - radius * 0.7, cy - radius * 0.35),
        width: radius * 0.5,
        height: radius * 0.4,
      ),
      // Южная Америка
      Rect.fromCenter(
        center: Offset(cx - radius * 0.55, cy + radius * 0.2),
        width: radius * 0.25,
        height: radius * 0.5,
      ),
      // Европа/Африка
      Rect.fromCenter(
        center: Offset(cx + radius * 0.1, cy - radius * 0.15),
        width: radius * 0.45,
        height: radius * 0.55,
      ),
      // Азия
      Rect.fromCenter(
        center: Offset(cx + radius * 0.6, cy - radius * 0.25),
        width: radius * 0.7,
        height: radius * 0.5,
      ),
      // Австралия
      Rect.fromCenter(
        center: Offset(cx + radius * 0.6, cy + radius * 0.4),
        width: radius * 0.25,
        height: radius * 0.2,
      ),
    ];

    for (final rect in continents) {
      canvas.drawOval(rect, paint);
    }
  }

  void _drawServers(
    Canvas canvas,
    Size size,
    double cx,
    double cy,
    double radius,
  ) {
    for (final server in servers) {
      // Конвертируем lat/lon в координаты карты
      final x = cx + radius * (server.longitude / 180);
      final y = cy - radius * (server.latitude / 90) * 0.9;

      if (x < 0 || x > size.width || y < 0 || y > size.height) continue;

      final isCurrent = currentServer?.id == server.id;
      final loadPercent = server.loadPercent;
      final pulseValue = pulseAnimation.value;

      // Цвет в зависимости от загрузки
      Color serverColor;
      if (loadPercent < 40) {
        serverColor = NeosTheme.sIceBlue;
      } else if (loadPercent < 70) {
        serverColor = const Color(0xFFFFAA00);
      } else {
        serverColor = const Color(0xFFFF3366);
      }

      // Пульсация для текущего сервера
      final pulseScale = isCurrent
          ? 1.0 + 0.3 * math.sin(pulseValue * 2 * math.pi)
          : 1.0;
      final baseSize = isCurrent ? 14.0 : 10.0;

      // Внешнее свечение
      if (isOnline && isCurrent) {
        final glowPaint = Paint()
          ..color = serverColor.withValues(alpha: 0.3 * pulseValue)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(x, y), baseSize * 2.5 * pulseScale, glowPaint);
      }

      // Кольцо загрузки
      final ringPaint = Paint()
        ..color = serverColor.withValues(alpha: 0.5)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(Offset(x, y), baseSize * pulseScale, ringPaint);

      // Точка сервера
      final dotPaint = Paint()
        ..color = isCurrent ? serverColor : serverColor.withValues(alpha: 0.7)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(x, y), baseSize * 0.5 * pulseScale, dotPaint);

      // Флаг/маркер для текущего
      if (isCurrent) {
        final textPainter = TextPainter(
          text: TextSpan(
            text: server.flagEmoji,
            style: const TextStyle(fontSize: 10),
          ),
          textDirection: TextDirection.ltr,
        );
        textPainter.layout();
        textPainter.paint(
          canvas,
          Offset(x - textPainter.width / 2, y - baseSize * 2),
        );
      }
    }
  }

  void _drawConnectionLines(
    Canvas canvas,
    Size size,
    double cx,
    double cy,
    double radius,
  ) {
    if (currentServer == null) return;

    final serverX = cx + radius * (currentServer!.longitude / 180);
    final serverY = cy - radius * (currentServer!.latitude / 90) * 0.9;

    final reactorX = cx;
    final reactorY = cy;

    // Кривая Безье для линии соединения
    final path = Path();
    path.moveTo(reactorX, reactorY);

    final ctrlX = (reactorX + serverX) / 2;
    final ctrlY = (reactorY + serverY) / 2 - radius * 0.3;

    path.quadraticBezierTo(ctrlX, ctrlY, serverX, serverY);

    // Градиентная линия
    final paint = Paint()
      ..shader =
          LinearGradient(
            colors: [
              NeosTheme.sIceBlue.withValues(alpha: 0.6),
              NeosTheme.sElectricPurple.withValues(alpha: 0.4),
              NeosTheme.sIceBlue.withValues(alpha: 0.6),
            ],
          ).createShader(
            Rect.fromPoints(
              Offset(reactorX, reactorY),
              Offset(serverX, serverY),
            ),
          )
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, paint);

    // Пунктирная анимированная линия сверху
    final dashPaint = Paint()
      ..color = NeosTheme.sIceBlue.withValues(alpha: 0.8)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final dashPath = Path();
    final totalLength = path.computeMetrics().first.length;
    final dashLength = 15.0;
    final gapLength = 10.0;
    final offset = (reactorAnimation.value * 50) % (dashLength + gapLength);

    for (final metric in path.computeMetrics()) {
      double distance = -offset;
      while (distance < totalLength) {
        final start = distance.clamp(0.0, totalLength);
        final end = (distance + dashLength).clamp(0.0, totalLength);
        if (end > start) {
          dashPath.addPath(metric.extractPath(start, end), Offset.zero);
        }
        distance += dashLength + gapLength;
      }
    }

    canvas.drawPath(dashPath, dashPaint);
  }

  void _drawDataPulses(
    Canvas canvas,
    Size size,
    double cx,
    double cy,
    double radius,
  ) {
    if (!isOnline || currentServer == null) return;

    final serverX = cx + radius * (currentServer!.longitude / 180);
    final serverY = cy - radius * (currentServer!.latitude / 90) * 0.9;
    final reactorX = cx;
    final reactorY = cy;

    // Импульсы движутся от реактора к серверу
    for (int i = 0; i < 3; i++) {
      final progress = (reactorAnimation.value * 3 + i / 3.0) % 1.0;
      final x = reactorX + (serverX - reactorX) * progress;
      final y = reactorY + (serverY - reactorY) * progress;

      final pulsePaint = Paint()
        ..color = const Color(0xFFFF3366)
            .withValues(alpha: 0.8 * (1.0 - progress))
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(x, y), 4.0 * (1.0 - progress) + 2, pulsePaint);
    }

    // Импульсы от сервера к реактору (входящий трафик)
    for (int i = 0; i < 2; i++) {
      final progress = (reactorAnimation.value * 2.5 + i / 2.0) % 1.0;
      final x = serverX + (reactorX - serverX) * progress;
      final y = serverY + (reactorY - serverY) * progress;

      final pulsePaint = Paint()
        ..color = NeosTheme.sIceBlue.withValues(alpha: 0.7 * (1.0 - progress))
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(x, y), 3.0 * (1.0 - progress) + 1.5, pulsePaint);
    }
  }

  void _drawHUD(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = NeosTheme.sIceBlue.withValues(alpha: 0.15)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    // Угловые скобки в углах экрана
    final bracketSize = 40.0;
    final corners = [
      Offset(bracketSize, bracketSize),
      Offset(size.width - bracketSize, bracketSize),
      Offset(bracketSize, size.height - bracketSize),
      Offset(size.width - bracketSize, size.height - bracketSize),
    ];

    for (int i = 0; i < corners.length; i++) {
      final corner = corners[i];
      final path = Path();
      final signX = i % 2 == 0 ? 1.0 : -1.0;
      final signY = i < 2 ? 1.0 : -1.0;

      path.moveTo(corner.dx, corner.dy);
      path.lineTo(corner.dx + signX * bracketSize, corner.dy);
      path.moveTo(corner.dx, corner.dy);
      path.lineTo(corner.dx, corner.dy + signY * bracketSize);

      canvas.drawPath(path, paint);
    }

    // Координатная сетка в углу
    final gridPaint = Paint()
      ..color = NeosTheme.sIceBlue.withValues(alpha: 0.08)
      ..strokeWidth = 0.3;

    for (int i = 0; i < 5; i++) {
      final y = 60 + i * 8.0;
      canvas.drawLine(Offset(60, y), Offset(80, y), gridPaint);
      final x = 60 + i * 8.0;
      canvas.drawLine(Offset(x, 60), Offset(x, 80), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// MARK: - Button Pattern Painter

class ButtonPatternPainter extends CustomPainter {
  final Color color;

  ButtonPatternPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.06)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    // Диагональные линии
    for (int i = -10; i < 20; i++) {
      final startX = i * 20.0;
      canvas.drawLine(
        Offset(startX, 0),
        Offset(startX + size.height, size.height),
        paint,
      );
    }

    // Угловые акценты
    final accentPaint = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final accentSize = 24.0;
    // Верхний левый
    Path path = Path();
    path.moveTo(0, accentSize);
    path.lineTo(0, 0);
    path.lineTo(accentSize, 0);
    canvas.drawPath(path, accentPaint);

    // Верхний правый
    path = Path();
    path.moveTo(size.width, accentSize);
    path.lineTo(size.width, 0);
    path.lineTo(size.width - accentSize, 0);
    canvas.drawPath(path, accentPaint);

    // Нижний левый
    path = Path();
    path.moveTo(0, size.height - accentSize);
    path.lineTo(0, size.height);
    path.lineTo(accentSize, size.height);
    canvas.drawPath(path, accentPaint);

    // Нижний правый
    path = Path();
    path.moveTo(size.width, size.height - accentSize);
    path.lineTo(size.width, size.height);
    path.lineTo(size.width - accentSize, size.height);
    canvas.drawPath(path, accentPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
