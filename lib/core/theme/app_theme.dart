import 'package:neos/core/appearance.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// НЕОСЬ — Дизайн-система
/// Secret Technology Organization / Cyberpunk / Dark Sci-Fi / Classified Interface
class NeosTheme {
  const NeosTheme();

  // ═══════════════════════════════════════════════════════
  // COLOR SYSTEM (static for direct access, instance getters delegate)
  // ═══════════════════════════════════════════════════════

  // Base
  static const Color _voidBlack = Color(0xFF000000);
  static const Color _void900 = Color(0xFF030303);
  static const Color _void800 = Color(0xFF080808);
  static const Color _void700 = Color(0xFF0D0D0D);

  // Graphite Scale
  static const Color _graphite900 = Color(0xFF111111);
  static const Color _graphite800 = Color(0xFF1A1A1A);
  static const Color _graphite700 = Color(0xFF242424);
  static const Color _graphite600 = Color(0xFF2E2E2E);
  static const Color _graphite500 = Color(0xFF3D3D3D);
  static const Color _graphite400 = Color(0xFF525252);

  // Accents
  static Color get _electricPurple => palettes[palette].$3;
  static Color get _electricPurpleDim => palette == 0
      ? const Color(0xFF9D3AE8)
      : Color.lerp(_electricPurple, Colors.black, .24)!;
  static Color get _electricPurpleGlow => palette == 0
      ? const Color(0xFFC970FF)
      : Color.lerp(_electricPurple, Colors.white, .26)!;

  static Color get _iceBlue => palettes[palette].$4;
  static Color get _iceBlueDim => palette == 0
      ? const Color(0xFF00A8CC)
      : Color.lerp(_iceBlue, Colors.black, .24)!;
  static Color get _iceBlueGlow => palette == 0
      ? const Color(0xFF4DE4FF)
      : Color.lerp(_iceBlue, Colors.white, .26)!;

  static const Color _coldSilver = Color(0xFFE8E8E8);
  static const Color _coldSilverDim = Color(0xFFB8B8B8);
  static const Color _coldSilverMuted = Color(0xFF888888);

  static const Color _signalRed = Color(0xFFFF2D4D);
  static const Color _signalRedDim = Color(0xFFCC233D);
  static const Color _signalRedGlow = Color(0xFFFF5D75);

  static const Color _whitePure = Color(0xFFFFFFFF);

  // Success / Warning
  static const Color _successGreen = Color(0xFF00B894);
  static const Color _warningAmber = Color(0xFFFDCB6E);

  // Instance getters (delegate to static)
  Color get voidBlack => _voidBlack;
  Color get void900 => _void900;
  Color get void800 => _void800;
  Color get void700 => _void700;

  Color get graphite900 => _graphite900;
  Color get graphite800 => _graphite800;
  Color get graphite700 => _graphite700;
  Color get graphite600 => _graphite600;
  Color get graphite500 => _graphite500;
  Color get graphite400 => _graphite400;

  Color get electricPurple => _electricPurple;
  Color get electricPurpleDim => _electricPurpleDim;
  Color get electricPurpleGlow => _electricPurpleGlow;

  Color get iceBlue => _iceBlue;
  Color get iceBlueDim => _iceBlueDim;
  Color get iceBlueGlow => _iceBlueGlow;

  Color get coldSilver => _coldSilver;
  Color get coldSilverDim => _coldSilverDim;
  Color get coldSilverMuted => _coldSilverMuted;

  Color get signalRed => _signalRed;
  Color get signalRedDim => _signalRedDim;
  Color get signalRedGlow => _signalRedGlow;

  Color get whitePure => _whitePure;
  Color get successGreen => _successGreen;
  Color get warningAmber => _warningAmber;

  // Static accessors for direct class access
  static Color get sVoidBlack => _voidBlack;
  static Color get sVoid900 => _void900;
  static Color get sVoid800 => _void800;
  static Color get sVoid700 => _void700;
  static Color get sGraphite900 => _graphite900;
  static Color get sGraphite800 => _graphite800;
  static Color get sGraphite700 => _graphite700;
  static Color get sGraphite600 => _graphite600;
  static Color get sGraphite500 => _graphite500;
  static Color get sGraphite400 => _graphite400;
  static Color get sElectricPurple => _electricPurple;
  static Color get sElectricPurpleDim => _electricPurpleDim;
  static Color get sElectricPurpleGlow => _electricPurpleGlow;
  static Color get sIceBlue => _iceBlue;
  static Color get sIceBlueDim => _iceBlueDim;
  static Color get sIceBlueGlow => _iceBlueGlow;
  static Color get sColdSilver => _coldSilver;
  static Color get sColdSilverDim => _coldSilverDim;
  static Color get sColdSilverMuted => _coldSilverMuted;
  static Color get sSignalRed => _signalRed;
  static Color get sSignalRedDim => _signalRedDim;
  static Color get sSignalRedGlow => _signalRedGlow;
  static Color get sWhitePure => _whitePure;
  static Color get sSuccessGreen => _successGreen;
  static Color get sWarningAmber => _warningAmber;

  // ═══════════════════════════════════════════════════════
  // GRADIENTS
  // ═══════════════════════════════════════════════════════

  static const LinearGradient _gradientCore = LinearGradient(
    colors: [Color(0xFF1A0A2E), Color(0xFF080414), Color(0xFF000000)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient get _gradientPurple => LinearGradient(
    colors: [_electricPurple, _electricPurpleDim],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient get _gradientBlue => LinearGradient(
    colors: [_iceBlue, _iceBlueDim],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient _gradientSilver = LinearGradient(
    colors: [_coldSilver, _coldSilverDim],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient _gradientVoid = LinearGradient(
    colors: [_void900, _voidBlack],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static SweepGradient get _gradientOrbit => SweepGradient(
    colors: [
      Colors.transparent,
      _electricPurple,
      Colors.transparent,
      _iceBlue,
      Colors.transparent,
    ],
    stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    center: Alignment.center,
  );

  LinearGradient get gradientCore => _gradientCore;
  LinearGradient get gradientPurple => _gradientPurple;
  LinearGradient get gradientBlue => _gradientBlue;
  LinearGradient get gradientSilver => _gradientSilver;
  LinearGradient get gradientVoid => _gradientVoid;
  SweepGradient get gradientOrbit => _gradientOrbit;

  static LinearGradient get sGradientCore => _gradientCore;
  static LinearGradient get sGradientPurple => _gradientPurple;
  static LinearGradient get sGradientBlue => _gradientBlue;
  static LinearGradient get sGradientSilver => _gradientSilver;
  static LinearGradient get sGradientVoid => _gradientVoid;
  static SweepGradient get sGradientOrbit => _gradientOrbit;

  // ═══════════════════════════════════════════════════════
  // SHADOWS / GLOWS
  // ═══════════════════════════════════════════════════════

  static List<BoxShadow> get _glowPurple => [
    BoxShadow(
      color: _electricPurple.withValues(alpha: .3),
      blurRadius: 40,
      spreadRadius: 0,
    ),
    BoxShadow(
      color: _electricPurple.withValues(alpha: .15),
      blurRadius: 80,
      spreadRadius: 0,
    ),
  ];

  static List<BoxShadow> get _glowBlue => [
    BoxShadow(
      color: _iceBlue.withValues(alpha: .3),
      blurRadius: 40,
      spreadRadius: 0,
    ),
    BoxShadow(
      color: _iceBlue.withValues(alpha: .15),
      blurRadius: 80,
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> _glowRed = [
    BoxShadow(color: Color(0x66FF2D4D), blurRadius: 30, spreadRadius: 0),
    BoxShadow(color: Color(0x33FF2D4D), blurRadius: 60, spreadRadius: 0),
  ];

  static const List<BoxShadow> _glowSilver = [
    BoxShadow(color: Color(0x1AE8E8E8), blurRadius: 20, spreadRadius: 0),
  ];

  static const List<BoxShadow> _elevation1 = [
    BoxShadow(color: Colors.black, blurRadius: 20, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> _elevation2 = [
    BoxShadow(color: Colors.black, blurRadius: 60, offset: Offset(0, 20)),
  ];

  List<BoxShadow> get glowPurple => _glowPurple;
  List<BoxShadow> get glowBlue => _glowBlue;
  List<BoxShadow> get glowRed => _glowRed;
  List<BoxShadow> get glowSilver => _glowSilver;
  List<BoxShadow> get elevation1 => _elevation1;
  List<BoxShadow> get elevation2 => _elevation2;

  static List<BoxShadow> get sGlowPurple => _glowPurple;
  static List<BoxShadow> get sGlowBlue => _glowBlue;
  static List<BoxShadow> get sGlowRed => _glowRed;
  static List<BoxShadow> get sGlowSilver => _glowSilver;
  static List<BoxShadow> get sElevation1 => _elevation1;
  static List<BoxShadow> get sElevation2 => _elevation2;

  // ═══════════════════════════════════════════════════════
  // SPACING
  // ═══════════════════════════════════════════════════════

  static const double _spaceXs = 4;
  static const double _spaceSm = 8;
  static const double _spaceMd = 16;
  static const double _spaceLg = 24;
  static const double _spaceXl = 32;
  static const double _space2Xl = 48;
  static const double _space3Xl = 64;

  double get spaceXs => _spaceXs;
  double get spaceSm => _spaceSm;
  double get spaceMd => _spaceMd;
  double get spaceLg => _spaceLg;
  double get spaceXl => _spaceXl;
  double get space2Xl => _space2Xl;
  double get space3Xl => _space3Xl;

  static double get sSpaceXs => _spaceXs;
  static double get sSpaceSm => _spaceSm;
  static double get sSpaceMd => _spaceMd;
  static double get sSpaceLg => _spaceLg;
  static double get sSpaceXl => _spaceXl;
  static double get sSpace2Xl => _space2Xl;
  static double get sSpace3Xl => _space3Xl;

  // ═══════════════════════════════════════════════════════
  // BORDER RADIUS
  // ═══════════════════════════════════════════════════════

  static const double _radiusSm = 4;
  static const double _radiusMd = 8;
  static const double _radiusLg = 12;
  static const double _radiusXl = 16;
  static const double _radius2Xl = 24;
  static const double _radiusFull = 9999;

  double get radiusSm => _radiusSm;
  double get radiusMd => _radiusMd;
  double get radiusLg => _radiusLg;
  double get radiusXl => _radiusXl;
  double get radius2Xl => _radius2Xl;
  double get radiusFull => _radiusFull;

  static double get sRadiusSm => _radiusSm;
  static double get sRadiusMd => _radiusMd;
  static double get sRadiusLg => _radiusLg;
  static double get sRadiusXl => _radiusXl;
  static double get sRadius2Xl => _radius2Xl;
  static double get sRadiusFull => _radiusFull;

  // ═══════════════════════════════════════════════════════
  // TRANSITIONS
  // ═══════════════════════════════════════════════════════

  static const Duration _transitionFast = Duration(milliseconds: 150);
  static const Duration _transitionBase = Duration(milliseconds: 250);
  static const Duration _transitionSlow = Duration(milliseconds: 400);
  static const Duration _transitionElastic = Duration(milliseconds: 600);

  static const Curve _curveStandard = Curves.easeInOut;
  static const Curve _curveElastic = Curves.elasticOut;

  Duration get transitionFast => _transitionFast;
  Duration get transitionBase => _transitionBase;
  Duration get transitionSlow => _transitionSlow;
  Duration get transitionElastic => _transitionElastic;
  Curve get curveStandard => _curveStandard;
  Curve get curveElastic => _curveElastic;

  static Duration get sTransitionFast => _transitionFast;
  static Duration get sTransitionBase => _transitionBase;
  static Duration get sTransitionSlow => _transitionSlow;
  static Duration get sTransitionElastic => _transitionElastic;
  static Curve get sCurveStandard => _curveStandard;
  static Curve get sCurveElastic => _curveElastic;

  // ═══════════════════════════════════════════════════════
  // TYPOGRAPHY
  // ═══════════════════════════════════════════════════════

  static TextTheme _buildTextTheme(
    Color textPrimary,
    Color textSecondary,
    Color textMuted,
  ) {
    return GoogleFonts.spaceGroteskTextTheme().copyWith(
      displayLarge: GoogleFonts.orbitron(
        fontSize: 57,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.25,
        color: textPrimary,
        height: 1.05,
      ),
      displayMedium: GoogleFonts.orbitron(
        fontSize: 45,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.02,
        color: textPrimary,
        height: 1.1,
      ),
      displaySmall: GoogleFonts.orbitron(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.01,
        color: textPrimary,
        height: 1.1,
      ),
      headlineLarge: GoogleFonts.orbitron(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.01,
        color: textPrimary,
        height: 1.2,
      ),
      headlineMedium: GoogleFonts.orbitron(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.2,
      ),
      headlineSmall: GoogleFonts.orbitron(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: textPrimary,
        height: 1.25,
      ),
      titleLarge: GoogleFonts.spaceGrotesk(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.01,
        color: textPrimary,
        height: 1.3,
      ),
      titleMedium: GoogleFonts.spaceGrotesk(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.015,
        color: textPrimary,
        height: 1.4,
      ),
      titleSmall: GoogleFonts.spaceGrotesk(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.01,
        color: textPrimary,
        height: 1.4,
      ),
      bodyLarge: GoogleFonts.spaceGrotesk(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.02,
        color: textPrimary,
        height: 1.5,
      ),
      bodyMedium: GoogleFonts.spaceGrotesk(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.025,
        color: textSecondary,
        height: 1.5,
      ),
      bodySmall: GoogleFonts.spaceGrotesk(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.03,
        color: textMuted,
        height: 1.4,
      ),
      labelLarge: GoogleFonts.jetBrainsMono(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: textPrimary,
      ),
      labelMedium: GoogleFonts.jetBrainsMono(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: textSecondary,
      ),
      labelSmall: GoogleFonts.jetBrainsMono(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        color: textMuted,
      ),
    );
  }

  // ═══════════════════════════════════════════════════════
  // THEME DATA
  // ═══════════════════════════════════════════════════════

  ThemeData get darkTheme => _buildDarkTheme();
  ThemeData get lightTheme => _buildLightTheme();

  static ThemeData get sDarkTheme => const NeosTheme()._buildDarkTheme();
  static ThemeData get sLightTheme => const NeosTheme()._buildLightTheme();

  ThemeData _buildDarkTheme() {
    const Color textPrimary = _whitePure;
    const Color textSecondary = _coldSilverDim;
    const Color textMuted = _coldSilverMuted;
    final textOnAccent = _electricPurple.computeLuminance() > 0.18
        ? _voidBlack
        : _whitePure;
    const Color surface = _graphite900;
    const Color surfaceVariant = _graphite800;
    const Color outline = Color(0x1AFFFFFF);
    const Color outlineVariant = Color(0x0DFFFFFF);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary: _electricPurple,
        onPrimary: textOnAccent,
        primaryContainer: _electricPurpleDim,
        onPrimaryContainer: _whitePure,
        secondary: _iceBlue,
        onSecondary: _voidBlack,
        secondaryContainer: _iceBlueDim,
        onSecondaryContainer: _voidBlack,
        tertiary: _coldSilver,
        onTertiary: _voidBlack,
        error: _signalRed,
        onError: _whitePure,
        errorContainer: _signalRedDim,
        onErrorContainer: _whitePure,
        surface: surface,
        onSurface: textPrimary,
        surfaceContainerHighest: surfaceVariant,
        onSurfaceVariant: textSecondary,
        outline: outline,
        outlineVariant: outlineVariant,
        shadow: Colors.black,
        inverseSurface: _whitePure,
        onInverseSurface: _voidBlack,
        inversePrimary: _electricPurpleDim,
      ),
      scaffoldBackgroundColor: _voidBlack,
      canvasColor: _graphite900,

      appBarTheme: AppBarTheme(
        backgroundColor: _graphite900,
        foregroundColor: _whitePure,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Orbitron',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: _whitePure,
          letterSpacing: 0.02,
        ),
        iconTheme: const IconThemeData(color: _whitePure, size: 24),
        actionsIconTheme: const IconThemeData(color: _whitePure, size: 24),
      ),

      cardTheme: CardThemeData(
        color: _graphite900,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radiusXl),
          side: const BorderSide(color: Color(0x1AFFFFFF)),
        ),
        margin: EdgeInsets.zero,
        shadowColor: Colors.transparent,
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style:
            ElevatedButton.styleFrom(
              backgroundColor: _electricPurple,
              foregroundColor: textOnAccent,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(_radiusLg),
              ),
              textStyle: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.02,
              ),
            ).copyWith(
              overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
                if (states.contains(WidgetState.pressed)) {
                  return _whitePure.withValues(alpha: 0.1);
                }
                if (states.contains(WidgetState.hovered)) {
                  return _whitePure.withValues(alpha: 0.05);
                }
                return null;
              }),
            ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _electricPurple,
          side: BorderSide(color: _electricPurple, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_radiusLg),
          ),
          textStyle: const TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.02,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: _electricPurple,
          textStyle: const TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.02,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _graphite800,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusLg),
          borderSide: const BorderSide(color: Color(0x1AFFFFFF)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusLg),
          borderSide: const BorderSide(color: Color(0x1AFFFFFF)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusLg),
          borderSide: BorderSide(color: _electricPurple, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusLg),
          borderSide: const BorderSide(color: _signalRed, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusLg),
          borderSide: const BorderSide(color: _signalRed, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusLg),
          borderSide: const BorderSide(color: Color(0x0DFFFFFF)),
        ),
        labelStyle: TextStyle(color: textSecondary, fontFamily: 'SpaceGrotesk'),
        hintStyle: TextStyle(color: textMuted, fontFamily: 'SpaceGrotesk'),
        prefixIconColor: textMuted,
        suffixIconColor: textMuted,
        floatingLabelStyle: TextStyle(
          color: _electricPurple,
          fontFamily: 'SpaceGrotesk',
        ),
      ),

      textTheme: _buildTextTheme(textPrimary, textSecondary, textMuted),

      iconTheme: const IconThemeData(color: _coldSilverDim, size: 24),

      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.05),
        thickness: 1,
        space: 1,
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: _graphite900,
        selectedItemColor: _iceBlue,
        unselectedItemColor: _coldSilverMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        selectedLabelStyle: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontWeight: FontWeight.w400,
          fontSize: 11,
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _graphite900.withValues(alpha: 0.95),
        indicatorColor: _electricPurple.withValues(alpha: 0.15),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontFamily: 'SpaceGrotesk',
              color: _iceBlue,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            );
          }
          return const TextStyle(
            fontFamily: 'SpaceGrotesk',
            color: _coldSilverMuted,
            fontWeight: FontWeight.w400,
            fontSize: 12,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: _iceBlue, size: 24);
          }
          return const IconThemeData(color: _coldSilverMuted, size: 24);
        }),
        height: 72,
      ),

      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xf02a2b31),
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
          side: BorderSide(color: Color(0x40ffffff), width: .7),
        ),
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -.35,
        ),
        contentTextStyle: TextStyle(
          color: Color(0xffe4e5eb),
          fontSize: 15,
          height: 1.32,
        ),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: _graphite900,
        elevation: 24,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        modalBarrierColor: Color(0xBF000000),
      ),

      tabBarTheme: TabBarThemeData(
        labelColor: _iceBlue,
        unselectedLabelColor: _coldSilverMuted,
        indicatorColor: _electricPurple,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: const TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontWeight: FontWeight.w400,
          fontSize: 13,
        ),
        dividerColor: Colors.transparent,
      ),

      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: _graphite900,
          borderRadius: BorderRadius.circular(_radiusMd),
          border: Border.all(color: Color(0x1AFFFFFF)),
        ),
        textStyle: TextStyle(
          color: _coldSilver,
          fontFamily: 'SpaceGrotesk',
          fontSize: 12,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        preferBelow: false,
      ),

      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Color(0xf02a2c34),
        contentTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          height: 1.3,
          letterSpacing: -.2,
        ),
        actionTextColor: Color(0xff81c4ff),
        behavior: SnackBarBehavior.floating,
        insetPadding: EdgeInsets.fromLTRB(14, 8, 14, 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(23)),
          side: BorderSide(color: Color(0x4dffffff), width: .7),
        ),
        elevation: 8,
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: _electricPurple,
        linearTrackColor: _graphite800,
        circularTrackColor: _graphite800,
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return _electricPurple;
          return _coldSilverMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return _electricPurple.withValues(alpha: 0.3);
          }
          return _graphite600;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return _electricPurple;
          return _coldSilverMuted;
        }),
      ),

      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return _electricPurple;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(_whitePure),
        side: const BorderSide(color: Color(0x1AFFFFFF), width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radiusSm),
        ),
      ),

      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return _electricPurple;
          return _coldSilverMuted;
        }),
      ),

      sliderTheme: SliderThemeData(
        activeTrackColor: _electricPurple,
        inactiveTrackColor: _graphite600,
        thumbColor: _electricPurple,
        overlayColor: _electricPurple.withValues(alpha: 0.1),
        valueIndicatorColor: _electricPurple,
        valueIndicatorTextStyle: GoogleFonts.jetBrainsMono(
          color: _whitePure,
          fontSize: 12,
        ),
        activeTickMarkColor: _electricPurple,
        inactiveTickMarkColor: _coldSilverMuted,
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
      ),
    );
  }

  ThemeData _buildLightTheme() {
    // Light theme - simplified for now
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.light(
        primary: _electricPurple,
        onPrimary: _whitePure,
        secondary: _iceBlue,
        onSecondary: _whitePure,
        surface: _whitePure,
        onSurface: _voidBlack,
        error: _signalRed,
        onError: _whitePure,
      ),
      scaffoldBackgroundColor: _whitePure,
    );
  }
}

/// Backward compatibility class
class AppTheme {
  static const NeosTheme _theme = NeosTheme();

  static Color get voidBlack => _theme.voidBlack;
  static Color get graphite900 => _theme.graphite900;
  static Color get graphite800 => _theme.graphite800;
  static Color get graphite700 => _theme.graphite700;
  static Color get electricPurple => _theme.electricPurple;
  static Color get iceBlue => _theme.iceBlue;
  static Color get coldSilver => _theme.coldSilver;
  static Color get coldSilverMuted => _theme.coldSilverMuted;
  static Color get signalRed => _theme.signalRed;
  static Color get whitePure => _theme.whitePure;
  static Color get successGreen => _theme.successGreen;
  static Color get warningAmber => _theme.warningAmber;

  static LinearGradient get gradientCore => _theme.gradientCore;
  static LinearGradient get gradientPurple => _theme.gradientPurple;
  static LinearGradient get gradientBlue => _theme.gradientBlue;
  static LinearGradient get gradientSilver => _theme.gradientSilver;
  static LinearGradient get gradientVoid => _theme.gradientVoid;
  static SweepGradient get gradientOrbit => _theme.gradientOrbit;

  static List<BoxShadow> get glowPurple => _theme.glowPurple;
  static List<BoxShadow> get glowBlue => _theme.glowBlue;
  static List<BoxShadow> get glowRed => _theme.glowRed;
  static List<BoxShadow> get glowSilver => _theme.glowSilver;

  static double get spaceXs => _theme.spaceXs;
  static double get spaceSm => _theme.spaceSm;
  static double get spaceMd => _theme.spaceMd;
  static double get spaceLg => _theme.spaceLg;
  static double get spaceXl => _theme.spaceXl;
  static double get space2Xl => _theme.space2Xl;
  static double get space3Xl => _theme.space3Xl;

  static double get radiusSm => _theme.radiusSm;
  static double get radiusMd => _theme.radiusMd;
  static double get radiusLg => _theme.radiusLg;
  static double get radiusXl => _theme.radiusXl;
  static double get radius2Xl => _theme.radius2Xl;
  static double get radiusFull => _theme.radiusFull;

  static Duration get transitionFast => _theme.transitionFast;
  static Duration get transitionBase => _theme.transitionBase;
  static Duration get transitionSlow => _theme.transitionSlow;
  static Duration get transitionElastic => _theme.transitionElastic;
  static Curve get curveStandard => _theme.curveStandard;
  static Curve get curveElastic => _theme.curveElastic;

  static ThemeData get lightTheme => _theme.lightTheme;
  static ThemeData get darkTheme => _theme.darkTheme;
}
