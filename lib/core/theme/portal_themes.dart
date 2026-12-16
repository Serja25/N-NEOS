import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';

class PortalThemes extends StatelessWidget {
  const PortalThemes({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      final columns = (constraints.maxWidth / (107 * scale)).floor().clamp(1, 4);
      final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (index, colors) in palettes.indexed)
            SizedBox(
              width: width,
              child: _ThemeOption(
                index: index,
                name: tr(colors.$1, colors.$2),
                primary: colors.$3,
                secondary: colors.$4,
              ),
            ),
        ],
      );
    },
  );
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.index,
    required this.name,
    required this.primary,
    required this.secondary,
  });

  final int index;
  final String name;
  final Color primary;
  final Color secondary;

  @override
  Widget build(BuildContext context) {
    final active = palette == index;
    final radius = BorderRadius.circular(16);
    return Semantics(
      selected: active,
      button: true,
      label: name,
      excludeSemantics: true,
      onTap: () => changeAppearance(color: index),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: () => changeAppearance(color: index),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero : const Duration(milliseconds: 220),
            decoration: BoxDecoration(
              color: active ? primary.withValues(alpha: .13) : const Color(0xff08090f),
              borderRadius: radius,
              border: Border.all(color: active ? secondary : Colors.white12),
            ),
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 8, 2, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [secondary, primary.withValues(alpha: .45), primary.withValues(alpha: 0)],
                            stops: const [0, .35, 1],
                          ),
                        ),
                        child: Container(
                          width: 39,
                          height: 39,
                          padding: const EdgeInsets.all(1.6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: SweepGradient(colors: [primary, secondary, primary]),
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [secondary, primary, const Color(0xff090713)],
                                stops: const [0, .28, .83],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Text(name, textAlign: TextAlign.center, style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: active ? secondary : Colors.white,
                      )),
                    ],
                  ),
                ),
                if (active)
                  Positioned(right: 6, top: 6, child: Icon(Icons.check_circle, color: secondary, size: 16)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

