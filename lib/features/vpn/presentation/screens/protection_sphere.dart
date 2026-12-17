import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';

Future<bool> _reachable() async {
  for (final host in ['cp.cloudflare.com', 'connectivitycheck.gstatic.com']) {
    final client = HttpClient();
    try {
      Future<bool> check() async {
        final request = await client.getUrl(Uri.https(host, '/generate_204'));
        request.followRedirects = false;
        return (await request.close()).statusCode == 204;
      }

      if (await check().timeout(const Duration(seconds: 3))) {
        return true;
      }
    } on IOException {
      continue;
    } on TimeoutException {
      continue;
    } finally {
      client.close(force: true);
    }
  }
  return false;
}

class ProtectionSphere extends StatefulWidget {
  const ProtectionSphere({
    super.key,
    required this.active,
    required this.clock,
    required this.first,
    required this.second,
    this.probe = _reachable,
    this.onReachability,
  });
  final ValueChanged<bool>? onReachability;
  final bool active;
  final Animation<double> clock;
  final Color first, second;
  final Future<bool> Function() probe;
  @override
  State<ProtectionSphere> createState() => _SphereState();
}

class _SphereState extends State<ProtectionSphere>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final merge = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
    reverseDuration: const Duration(milliseconds: 850),
  );
  Timer? timer;
  int epoch = 0;
  bool visible = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    visible = TickerMode.valuesOf(context).enabled;
    restart();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    restart();
  }

  @override
  void didUpdateWidget(ProtectionSphere oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      restart();
    }
  }

  void restart() {
    timer?.cancel();
    final id = ++epoch;
    final state = WidgetsBinding.instance.lifecycleState;
    if (!widget.active) {
      merge.reverse();
      return;
    }
    // Opening the app switcher pauses probes without invalidating the last result.
    if (!visible || (state != null && state != AppLifecycleState.resumed)) {
      return;
    }
    poll(id);
  }

  Future<void> poll(int id) async {
    final ok = await widget.probe();
    if (id != epoch) {
      return;
    }
    widget.onReachability?.call(ok);
    if (ok) {
      merge.forward();
    } else {
      merge.reverse();
    }
    timer = Timer(Duration(seconds: ok ? 16 : 6), () => poll(id));
  }

  @override
  void dispose() {
    epoch++;
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    merge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: SpherePainter(widget.clock, merge, widget.first, widget.second),
    ),
  );
}

class SpherePainter extends CustomPainter {
  SpherePainter(this.clock, this.merge, this.first, this.second)
    : super(repaint: Listenable.merge([clock, merge]));
  final Animation<double> clock, merge;
  final Color first, second;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final t = clock.value * 2 * pi;
    final join = Curves.easeInOut.transform(min(1.0, merge.value * 2));
    final bloom = Curves.easeOutCubic.transform(max(0.0, merge.value * 2 - 1));
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 320);
    final ink = Paint();
    if (bloom > 0) {
      final r = 144 * bloom;
      final rect = Rect.fromCircle(center: Offset.zero, radius: r);
      canvas.rotate(.35 + .15 * sin(t));
      canvas.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              first.withValues(alpha: 0),
              second.withValues(alpha: .08 * bloom),
              first.withValues(alpha: .32 * bloom),
            ],
            stops: const [0, .78, 1],
          ).createShader(rect),
      );
      ink.style = PaintingStyle.stroke;
      ink.strokeWidth = .85;
      for (var i = 0; i < 8; i++) {
        ink.color = first.withValues(alpha: .17 * bloom);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: 2 * r * cos(t + pi * i / 8).abs(),
            height: r * 2,
          ),
          ink,
        );
      }
      for (var j = -3; j <= 3; j++) {
        final y = j * .25;
        final w = r * sqrt(1 - y * y);
        ink.color = second.withValues(alpha: .26 * bloom);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(0, r * y * .97),
            width: 2 * w,
            height: w * .45,
          ),
          ink,
        );
      }
      canvas.drawCircle(
        Offset.zero,
        r,
        ink
          ..color = first.withValues(alpha: .86 * bloom)
          ..strokeWidth = 1.6,
      );
      canvas.rotate(-.35 - .15 * sin(t));
      ink.style = PaintingStyle.fill;
    }
    for (var i = 0; i < 2; i++) {
      final color = i == 0 ? first : second;
      for (var k = 24; k >= 0; k--) {
        final a = t - k * .012;
        final u = 1 - k / 25;
        final phase = a * (i + 2) + i * pi + sin(5 * a + i) * .65;
        final radius = 108 + 23 * sin(7 * a + i * 3) + 9 * cos(11 * a + i);
        final pos =
            Offset.fromDirection(phase + join * pi, radius * (1 - join)) +
            Offset.fromDirection(a * 2 + i * pi, 144 * bloom);
        canvas.drawCircle(
          pos,
          4 * u,
          ink..color = color.withValues(alpha: .66 * u * u),
        );
        if (k == 0) {
          canvas.drawCircle(pos, 14, ink..color = color.withValues(alpha: .16));
          canvas.drawCircle(pos, 8, ink..color = color.withValues(alpha: .55));
          canvas.drawCircle(pos, 3.8, ink..color = const Color(0xffffffff));
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SpherePainter oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.merge != merge ||
      oldDelegate.first != first ||
      oldDelegate.second != second;
}
