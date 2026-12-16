import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DotPortal extends CustomPainter {
  DotPortal(this.phase, this.main, this.accent) : super(repaint: phase);
  final Animation<double> phase;
  final Color main, accent;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final t = phase.value * math.pi * 2;
    final paint = Paint();
    for (var ring = 0; ring < 6; ring++) {
      final count = 32 + ring * 7;
      for (var i = 0; i < count; i++) {
        final a = i * math.pi * 2 / count;
        final wave = math.cos(a * 3 + ring * .8 + t * (ring.isEven ? 1 : -1));
        final r = 57 + ring * 16 + wave * 5;
        final center =
            c +
            Offset.fromDirection(
              a + t * (ring.isEven ? 1 : -1) * (ring + 2) / count,
              r,
            );
        final radius = 1.95 + wave * 1.35;
        final color = Color.lerp(main, accent, (1 + wave) * .36)!;
        if (wave > .78) {
          canvas.drawCircle(
            center,
            radius * 2,
            paint..color = color.withValues(alpha: .09),
          );
        }
        canvas.drawCircle(
          center,
          radius,
          paint..color = color.withValues(alpha: .62 + .34 * wave),
        );
      }
    }
  }

  @override
  bool shouldRepaint(DotPortal old) =>
      old.main != main || old.accent != accent || old.phase != phase;
}

const _cols = 22, _rows = 10;
typedef _Cell = math.Point<int>;

class PortalGame extends StatefulWidget {
  const PortalGame({super.key});
  @override
  State<PortalGame> createState() => _PortalGameState();
}

class _PortalGameState extends State<PortalGame> with WidgetsBindingObserver {
  final random = math.Random();
  Timer? timer;
  SharedPreferences? prefs;
  late List<_Cell> snake;
  late _Cell direction, next, food;
  int best = 0;
  int get score => snake.length - 6;
  bool over = false, started = false;
  Offset drag = Offset.zero;
  void reset() {
    snake = List.generate(6, (i) => _Cell(8 - i, 5));
    direction = next = const _Cell(1, 0);
    food = const _Cell(14, 5);
    over = false;
  }

  @override
  void initState() {
    super.initState();
    reset();
    WidgetsBinding.instance.addObserver(this);
    SharedPreferences.getInstance().then((p) {
      if (!mounted) {
        return;
      }
      prefs = p;
      setState(() => best = math.max(best, p.getInt('neos.snake') ?? 0));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) == false) {
      stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && timer != null) {
      setState(stop);
    }
  }

  void stop() {
    timer?.cancel();
    timer = null;
  }

  @override
  void dispose() {
    stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void toggle() => setState(() {
    if (timer != null) {
      stop();
      return;
    }
    if (over) {
      reset();
    }
    started = true;
    timer = Timer.periodic(
      const Duration(milliseconds: 190),
      (_) => setState(step),
    );
  });
  void step() {
    direction = next;
    final head = snake.first + direction;
    final eat = head == food;
    if (head.x < 0 ||
        head.x >= _cols ||
        head.y < 0 ||
        head.y >= _rows ||
        snake.take(snake.length - (eat ? 0 : 1)).contains(head)) {
      over = true;
      stop();
      return;
    }
    snake.insert(0, head);
    if (!eat) {
      snake.removeLast();
      return;
    }
    if (score > best) {
      best = score;
      prefs?.setInt('neos.snake', best);
    }
    final free = [
      for (var y = 0; y < _rows; y++)
        for (var x = 0; x < _cols; x++)
          if (!snake.contains(_Cell(x, y))) _Cell(x, y),
    ];
    if (free.isEmpty) {
      over = true;
      stop();
      return;
    }
    food = free[random.nextInt(free.length)];
  }

  void steer(DragUpdateDetails d) {
    if (timer == null || direction != next) {
      return;
    }
    drag += d.delta;
    if (drag.distance < 9) {
      return;
    }
    final horizontal = drag.dx.abs() > drag.dy.abs();
    final turn = horizontal
        ? _Cell(drag.dx.sign.toInt(), 0)
        : _Cell(0, drag.dy.sign.toInt());
    if (turn.x * direction.x + turn.y * direction.y == 0) {
      next = turn;
    }
    drag = Offset.zero;
  }

  @override
  Widget build(BuildContext context) {
    final color = palettes[palette].$3, light = palettes[palette].$4;
    final label = timer != null
        ? tr('Пауза', 'Pause')
        : over
        ? tr('Ещё раз', 'Retry')
        : started
        ? tr('Продолжить', 'Resume')
        : tr('Играть', 'Play');
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xe6070911),
        border: Border.all(color: color.withValues(alpha: .52)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tr(
                          'ЗМЕЙКА  ·  $score    РЕКОРД  $best',
                          'SNAKE  ·  $score    BEST  $best',
                        ),
                        style: TextStyle(
                          color: light,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: label,
                    onPressed: toggle,
                    icon: Icon(
                      timer == null
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      color: light,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                key: const Key('snake-board'),
                behavior: HitTestBehavior.opaque,
                onTap: timer == null ? toggle : null,
                onPanStart: (_) => drag = Offset.zero,
                onPanUpdate: steer,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(painter: _Board(snake, food, color, light)),
                    if (timer == null)
                      Align(
                        alignment: const Alignment(0, .78),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ColoredBox(
                            color: const Color(0xee080912),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Text(
                                label +
                                    tr(
                                      '  ·  Управление свайпами',
                                      '  ·  Swipe to steer',
                                    ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Board extends CustomPainter {
  _Board(this.snake, this.food, this.color, this.light);
  final List<_Cell> snake;
  final _Cell food;
  final Color color, light;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width / _cols, size.height / _rows);
    if (unit <= 0) {
      return;
    }
    canvas.translate(
      (size.width - _cols * unit) / 2,
      (size.height - _rows * unit) / 2,
    );
    Offset center(_Cell p) => Offset((p.x + .5) * unit, (p.y + .5) * unit);
    final brush = Paint()..color = light.withValues(alpha: .2);
    for (var y = 0; y < _rows; y++) {
      for (var x = 0; x < _cols; x++) {
        canvas.drawCircle(center(_Cell(x, y)), .9, brush);
      }
    }
    void glow(_Cell p, Color c) {
      canvas.drawCircle(
        center(p),
        unit * .58,
        Paint()
          ..color = c
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, unit * .5),
      );
      canvas.drawCircle(center(p), unit * .37, brush..color = c);
      canvas.drawCircle(center(p), unit * .17, brush..color = Colors.white);
    }

    glow(food, color);
    for (var i = snake.length - 1; i > 0; i--) {
      canvas.drawCircle(
        center(snake[i]),
        unit * .39,
        brush..color = light.withValues(alpha: 1 - .74 * i / snake.length),
      );
    }
    glow(snake.first, light);
  }

  @override
  bool shouldRepaint(_Board old) => true;
}
