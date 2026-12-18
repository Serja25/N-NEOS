import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../features/vpn/presentation/screens/portal_game.dart';
import '../../features/vpn/presentation/screens/portal_motion.dart';
import '../appearance.dart';
import '../theme/app_theme.dart';

const _length = Duration(milliseconds: 2300);
const _ink = Color(0xff020805);
const _green = Color(0xff72fba0);

double _phase(double progress, double start, double end) =>
    ((progress - start) / (end - start)).clamp(0, 1).toDouble();

/// Tags the real portal artwork for an exact splash-to-home transition.
class FirstLaunchPortalAnchor extends StatelessWidget {
  const FirstLaunchPortalAnchor({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_PortalAnchorScope>();
    return scope == null
        ? child
        : CompositedTransformTarget(
            key: scope.anchor,
            link: scope.link,
            child: child,
          );
  }
}

class _PortalAnchorScope extends InheritedWidget {
  const _PortalAnchorScope({
    required this.anchor,
    required this.link,
    required super.child,
  });
  final GlobalKey anchor;
  final LayerLink link;

  @override
  bool updateShouldNotify(_PortalAnchorScope oldWidget) =>
      oldWidget.anchor != anchor || oldWidget.link != link;
}

/// A layer over the initial route, not a route that can consume links.
class FirstLaunchSplash extends StatefulWidget {
  const FirstLaunchSplash({super.key, required this.child});
  final Widget child;

  @override
  State<FirstLaunchSplash> createState() => _FirstLaunchSplashState();
}

class _FirstLaunchSplashState extends State<FirstLaunchSplash> {
  final _portal = GlobalKey();
  final _surface = GlobalKey();
  final _portalLink = LayerLink();
  late final Timer _timer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_length, () {
      if (mounted) setState(() => _visible = false);
    });
  }

  _PortalGeometry? _portalGeometry() {
    final portal = _portal.currentContext?.findRenderObject();
    final surface = _surface.currentContext?.findRenderObject();
    if (portal is! RenderBox ||
        !portal.hasSize ||
        !portal.attached ||
        surface is! RenderBox ||
        !surface.hasSize ||
        !surface.attached) {
      return null;
    }
    final center = surface.globalToLocal(
      portal.localToGlobal(portal.size.center(Offset.zero)),
    );
    final extent = portal.size.shortestSide;
    if (!center.isFinite || !extent.isFinite || extent <= 0) return null;
    return _PortalGeometry(center, extent, link: _portalLink);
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
      key: _surface,
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: _visible,
          child: ExcludeSemantics(
            excluding: _visible,
            child: IgnorePointer(
              ignoring: _visible,
              child: _PortalAnchorScope(
                anchor: _portal,
                link: _portalLink,
                child: widget.child,
              ),
            ),
          ),
        ),
        if (_visible)
          Positioned.fill(
            key: const Key('first-launch-splash'),
            child: reduceMotion
                ? const _MatrixIntro(progress: .57)
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: _length,
                    builder: (_, progress, _) => Opacity(
                      opacity: 1.0 - _phase(progress, .87, 1),
                      child: _MatrixIntro(
                        progress: progress,
                        portal: progress > .51 ? _portalGeometry() : null,
                      ),
                    ),
                  ),
          ),
      ],
    );
  }
}

class _PortalGeometry {
  const _PortalGeometry(this.center, this.extent, {this.link});
  final Offset center;
  final double extent;
  final LayerLink? link;
}

class _MatrixIntro extends StatelessWidget {
  const _MatrixIntro({required this.progress, this.portal});
  final double progress;
  final _PortalGeometry? portal;

  @override
  Widget build(BuildContext context) {
    final cover = MediaQuery.paddingOf(context);
    final reveal = Curves.easeOut.transform(_phase(progress, .21, .46));
    final dissolve = _phase(progress, .58, .77);
    final gather = Curves.easeInOut.transform(_phase(progress, .57, .88));
    final ringReveal = Curves.easeOut.transform(_phase(progress, .73, .90));
    // One subdued chromatic split, not a flickering warning or screen flash.
    final split = math.max(0.0, 1 - (progress - .29).abs() / .075);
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
    const neos = NeosTheme();
    return Material(
      color: _ink,
      child: LayoutBuilder(
        builder: (_, bounds) {
          final start = Offset(
            bounds.maxWidth / 2,
            (bounds.maxHeight + cover.top - cover.bottom) / 2 - 7,
          );
          final target =
              portal ??
              _PortalGeometry(
                start,
                math.min(300.0, bounds.biggest.shortestSide),
              );
          final ring = SizedBox.square(
            dimension: target.extent,
            child: Opacity(
              key: const Key('first-launch-portal'),
              opacity: ringReveal,
              child: CustomPaint(
                painter: portalMotion == 0
                    ? DotPortal(
                        AlwaysStoppedAnimation(progress),
                        neos.electricPurple,
                        neos.iceBlue,
                      )
                    : MotionArt(
                        AlwaysStoppedAnimation(progress),
                        portalMotion,
                        neos.electricPurple,
                        neos.iceBlue,
                      ),
              ),
            ),
          );
          final link = target.link;
          return Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(painter: _CodeRain(progress, reveal)),
              ),
              if (ringReveal > 0)
                if (link != null)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: CompositedTransformFollower(
                      link: link,
                      targetAnchor: Alignment.center,
                      followerAnchor: Alignment.center,
                      showWhenUnlinked: false,
                      child: ring,
                    ),
                  )
                else
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: target.center,
                      width: target.extent,
                      height: target.extent,
                    ),
                    child: ring,
                  ),
              if (progress > .56 && gather < 1)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _PortalParticles(
                      progress: gather,
                      intensity: _phase(progress, .56, .64) * (1 - ringReveal),
                      start: start,
                      portal: target,
                      first: neos.electricPurple,
                      second: neos.iceBlue,
                    ),
                  ),
                ),
              SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Opacity(
                        alwaysIncludeSemantics: true,
                        opacity: reveal * (1 - dissolve),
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
          );
        },
      ),
    );
  }
}

class _PortalParticles extends CustomPainter {
  const _PortalParticles({
    required this.progress,
    required this.intensity,
    required this.start,
    required this.portal,
    required this.first,
    required this.second,
  });

  final double progress;
  final double intensity;
  final Offset start;
  final _PortalGeometry portal;
  final Color first;
  final Color second;

  // Low-resolution strokes of НЕОСЬ align the first dots with the letters.
  static const _strokes = [
    ['10001', '10001', '10001', '11111', '10001', '10001', '10001'],
    ['11111', '10000', '10000', '11110', '10000', '10000', '11111'],
    ['01110', '10001', '10001', '10001', '10001', '10001', '01110'],
    ['01111', '10000', '10000', '10000', '10000', '10000', '01111'],
    ['10000', '10000', '10000', '11110', '10001', '10001', '11110'],
  ];
  static final _dots = [
    for (final (letter, rows) in _strokes.indexed)
      for (final (y, row) in rows.indexed)
        for (var x = 0; x < row.length; x++)
          if (row[x] == '1')
            Offset((letter - 2) * 34 + (x - 2) * 5, (y - 3) * 5),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final scale = math.min(1.0, math.max(0, size.width - 48) / 198);
    for (final (i, dot) in _dots.indexed) {
      final spin = i * 2.39996323;
      final radius = portal.extent / 300 * (74 + (i % 4) * 15);
      final destination = portal.center + Offset.fromDirection(spin, radius);
      final bend = Offset.fromDirection(
        spin + .78,
        math.sin(progress * math.pi) * (16 + i % 23),
      );
      final point =
          Offset.lerp(start + dot * scale, destination, progress)! + bend;
      final ringColor = Color.lerp(first, second, (i % 11) / 10)!;
      final color = Color.lerp(_green, ringColor, progress)!;
      canvas.drawCircle(
        point,
        1.4 + (i % 4) * .32,
        paint..color = color.withValues(alpha: intensity * .9),
      );
    }
  }

  @override
  bool shouldRepaint(_PortalParticles old) =>
      old.progress != progress ||
      old.intensity != intensity ||
      old.start != start ||
      old.portal.center != portal.center ||
      old.portal.extent != portal.extent ||
      old.first != first ||
      old.second != second;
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
