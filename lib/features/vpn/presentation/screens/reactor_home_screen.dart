import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

import 'protocol_settings.dart';
import 'portal_game.dart';
import 'portal_motion.dart';
import 'protection_sphere.dart';

import 'package:neos/core/theme/portal_themes.dart';
import 'package:neos/core/appearance.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/theme/app_theme.dart';

import '../../data/vpn_service.dart';
import '../../data/phone_profiles.dart';
import 'phone_profiles_screen.dart';
import '../bloc/vpn_bloc.dart';
import 'reactor_painters.dart';
import 'server_map_screen.dart';
import 'wireguard_qr_scanner_screen.dart';

/// Главный экран НЕОСЬ с энергетическим порталом и голографической картой
class ReactorHomeScreen extends StatefulWidget {
  const ReactorHomeScreen({super.key});

  @override
  State<ReactorHomeScreen> createState() => _ReactorHomeScreenState();
}

class _ReactorHomeScreenState extends State<ReactorHomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  var _inbox = PhoneProfiles();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(VPNService.getStatus());
      unawaited(_syncPhone());
    }
  }

  Future<void> _syncPhone() async {
    if (_inbox.busy || _resetting) return;
    await _inbox.sync();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (_inbox.hasNewProfiles) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Доступны профили НЕОСЬ', 'New НЕОСЬ profiles')),
          action: SnackBarAction(
            label: tr('Открыть', 'Open'),
            onPressed: _openProfiles,
          ),
        ),
      );
    }
  }

  Future<void> _openProfiles() async {
    unawaited(_syncPhone());
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => PhoneProfilesScreen(inbox: _inbox)),
    );
    if (!mounted || result == null) return;
    final state = context.read<VPNBloc>().state;
    if (state.isConnected || state.isConnecting) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Сначала отключите VPN для смены профиля.',
              'Disconnect VPN before changing profiles.',
            ),
          ),
        ),
      );
      return;
    }
    if (result == 'scan') return _scanServerProfile();
    try {
      final server = await VPNService.importProfile(result, fromPanel: true);
      if (!mounted) return;
      context.read<VPNBloc>().add(VPNProfileImported(server));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Профиль выбран. Нажмите на ядро.',
              'Profile selected. Tap the core.',
            ),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('Не удалось выбрать профиль.', 'Could not select profile.'),
          ),
        ),
      );
    }
  }

  late final AnimationController _reactorController;
  late final AnimationController _pulseController;
  late final AnimationController _particleController;
  late final AnimationController _scanlineController;
  late final AnimationController _connectionWaveController;

  bool _showConnectionConfirmed = false;
  Timer? _confirmationTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_syncPhone());
    _reactorController = AnimationController(
      duration: const Duration(seconds: 8),
      vsync: this,
    )..repeat();

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    )..repeat(reverse: true);

    _particleController = AnimationController(
      duration: const Duration(seconds: 20),
      vsync: this,
    )..repeat();

    _scanlineController = AnimationController(
      duration: const Duration(seconds: 4),
      vsync: this,
    )..repeat();

    _connectionWaveController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reactorController.dispose();
    _pulseController.dispose();
    _particleController.dispose();
    _scanlineController.dispose();
    _connectionWaveController.dispose();
    _confirmationTimer?.cancel();
    super.dispose();
  }

  void _onConnectPressed(BuildContext context, VPNState state) {
    if (state.isConnected) {
      context.read<VPNBloc>().add(VPNDisconnect());
    } else if (!state.isConnecting) {
      if (state.selectedServer == null) {
        _openProfiles();
      } else {
        _triggerConnectionAnimation();
        context.read<VPNBloc>().add(VPNConnect());
      }
    }
  }

  Future<void> _scanServerProfile() async {
    final profile = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const WireGuardQrScannerScreen(),
      ),
    );
    if (!mounted || profile == null) return;

    try {
      PhoneProfiles.qrReceipt(profile);
      _inbox.message = null;
      final accepted = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) =>
              PhoneProfilesScreen(inbox: _inbox, qrProfile: profile),
        ),
      );
      if (!mounted || accepted != true) return;
      final server = await VPNService.importProfile(profile);
      if (!mounted) return;
      context.read<VPNBloc>().add(VPNProfileImported(server));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Профиль сохранён. Нажмите на ядро.',
                'Profile saved. Tap the core.',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'QR-код не удалось сохранить. Проверьте профиль сервера.',
                'Cannot save QR. Check the server profile.',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _triggerConnectionAnimation() {
    _connectionWaveController.forward(from: 0);
    _showConnectionConfirmed = false;
  }

  void _showConnectionSuccess() {
    setState(() => _showConnectionConfirmed = true);
    _confirmationTimer?.cancel();
    _confirmationTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showConnectionConfirmed = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return ValueListenableBuilder<int>(
      valueListenable: appearance,
      builder: (_, rev, child) => BlocListener<VPNBloc, VPNState>(
        listenWhen: (old, next) => old.status != next.status,
        listener: (context, state) {
          if (state.isConnected && !_showConnectionConfirmed) {
            _showConnectionSuccess();
          }
        },
        child: Scaffold(
          backgroundColor: neos.voidBlack,
          body: Stack(
            children: [
              // Фон: сканирующие линии + частицы + цифровой шум
              Positioned.fill(
                child: PortalSky(
                  _reactorController,
                  neos.iceBlue,
                  neos.electricPurple,
                ),
              ),
              if (skyMotion == 0) ...[
                _buildBackground(neos),
                _buildHolographicMap(neos),
              ],

              if (gameMode)
                Column(
                  children: [
                    _buildTopPanel(neos),
                    Expanded(
                      child: SafeArea(
                        top: false,
                        bottom: false,
                        child: Flex(
                          direction:
                              MediaQuery.orientationOf(context) ==
                                  Orientation.landscape
                              ? Axis.horizontal
                              : Axis.vertical,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  _portal(neos),
                                  IgnorePointer(
                                    child: _buildConnectionWave(neos),
                                  ),
                                ],
                              ),
                            ),
                            const Expanded(
                              flex: 5,
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                child: PortalGame(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildBottomPanel(neos),
                  ],
                )
              else ...[
                _portal(neos),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _buildTopPanel(neos),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: _buildBottomPanel(neos),
                ),
                IgnorePointer(child: _buildConnectionWave(neos)),
              ],
              if (_resetting)
                const Positioned.fill(
                  child: ModalBarrier(
                    dismissible: false,
                    color: Colors.black54,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // MARK: - Background

  Widget _buildBackground(NeosTheme neos) {
    return Stack(
      children: [
        // Цифровой шум / сканлайны
        AnimatedBuilder(
          animation: _scanlineController,
          builder: (_, __) => CustomPaint(
            size: Size.infinite,
            painter: ScanlinePainter(_scanlineController.value),
          ),
        ),

        // Частицы данных
        AnimatedBuilder(
          animation: _particleController,
          builder: (_, __) => CustomPaint(
            size: Size.infinite,
            painter: ParticlePainter(_particleController.value),
          ),
        ),

        // Градиентное свечение за порталом
        Center(
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (_, __) => Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _isOnline
                        ? neos.iceBlue.withValues(
                            alpha: 0.12 * _pulseController.value,
                          )
                        : neos.electricPurple.withValues(
                            alpha: 0.12 * _pulseController.value,
                          ),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // MARK: - Holographic Map

  Widget _buildHolographicMap(NeosTheme neos) {
    return Positioned.fill(
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ServerMapScreen()),
        ),
        child: ClipRect(
          child: CustomPaint(
            painter: HolographicMapPainter(
              reactorAnimation: _reactorController,
              pulseAnimation: _pulseController,
              isOnline: _isOnline,
              servers: _currentServers,
              currentServer: _currentServer,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }

  // MARK: - Energy Portal (Main Visual)

  Widget _portal(NeosTheme neos) => BlocBuilder<VPNBloc, VPNState>(
    builder: (context, vpn) => Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: ProtectionSphere(
                active: vpn.isConnected,
                clock: _reactorController,
                first: neos.iceBlue,
                second: neos.electricPurple,
              ),
            ),
          ),
          IgnorePointer(
            child: gameMode || portalMotion != 0
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox.square(
                      dimension: 300,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: portalMotion != 0
                                  ? MotionArt(
                                      _reactorController,
                                      portalMotion,
                                      _isOnline
                                          ? neos.iceBlue
                                          : neos.electricPurple,
                                      _isOnline
                                          ? neos.electricPurple
                                          : neos.iceBlue,
                                    )
                                  : DotPortal(
                                      _reactorController,
                                      _isOnline
                                          ? neos.iceBlue
                                          : neos.electricPurple,
                                      _isOnline
                                          ? neos.electricPurple
                                          : neos.iceBlue,
                                    ),
                            ),
                          ),
                          _buildCore(_isOnline, _isConnecting, neos),
                        ],
                      ),
                    ),
                  )
                : _buildEnergyPortal(neos),
          ),
          BlocBuilder<VPNBloc, VPNState>(
            builder: (context, state) => Semantics(
              button: true,
              enabled: !state.isConnecting,
              label: state.isConnected
                  ? tr('Отключить VPN', 'Disconnect VPN')
                  : tr('Включить VPN', 'Connect VPN'),
              child: GestureDetector(
                key: const Key('portal'),
                behavior: HitTestBehavior.opaque,
                onTap: state.isConnecting
                    ? null
                    : () => _onConnectPressed(context, state),
                child: const SizedBox.square(dimension: 112),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildEnergyPortal(NeosTheme neos) {
    return AnimatedBuilder(
      animation: Listenable.merge([_reactorController, _pulseController]),
      builder: (_, __) {
        final isOnline = _isOnline;
        final isConnecting = _isConnecting;

        return Stack(
          alignment: Alignment.center,
          children: [
            // Внешние орбитальные кольца (3 слоя)
            ...List.generate(
              3,
              (i) => _buildOrbitRing(i, isOnline, isConnecting, neos),
            ),

            // Магнитное поле / пульсация
            _buildMagneticField(isOnline, neos),

            // Центральное ядро
            _buildCore(isOnline, isConnecting, neos),

            // Внутренний вращающийся ринг
            _buildInnerRing(isOnline, neos),

            // Частицы вокруг ядра
            ...List.generate(12, (i) => _buildCoreParticle(i, isOnline, neos)),
          ],
        );
      },
    );
  }

  Widget _buildOrbitRing(
    int index,
    bool isOnline,
    bool isConnecting,
    NeosTheme neos,
  ) {
    final size = 170.0 + index * 50.0;
    final speed = 1.0 + index * 0.25;
    final baseColor = isOnline ? neos.iceBlue : neos.electricPurple;

    return AnimatedBuilder(
      animation: _reactorController,
      builder: (_, __) => Transform.rotate(
        angle:
            _reactorController.value *
            2 *
            math.pi *
            speed *
            (index.isEven ? 1 : -1),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: baseColor.withValues(
                alpha:
                    0.12 +
                    0.08 *
                        math.sin(
                          _reactorController.value * 4 * math.pi + index,
                        ),
              ),
              width: 1.5,
            ),
          ),
          child: CustomPaint(
            painter: OrbitSegmentPainter(
              color: baseColor,
              progress: _reactorController.value * speed,
              segmentCount: 8 + index * 3,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMagneticField(bool isOnline, NeosTheme neos) {
    final baseColor = isOnline ? neos.iceBlue : neos.electricPurple;

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (_, __) => Container(
        width: 150,
        height: 150,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: baseColor.withValues(alpha: 0.25 * _pulseController.value),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: baseColor.withValues(alpha: 0.35 * _pulseController.value),
              blurRadius: 40,
              spreadRadius: 15,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCore(bool isOnline, bool isConnecting, NeosTheme neos) {
    final coreColor = isOnline ? neos.iceBlue : neos.electricPurple;
    final glowColor = isOnline ? neos.iceBlue : neos.electricPurple;
    final secondaryColor = isOnline ? neos.electricPurple : neos.iceBlue;

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (_, __) =>
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  coreColor,
                  coreColor.withValues(alpha: 0.8),
                  secondaryColor.withValues(alpha: 0.4),
                  Colors.transparent,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: glowColor.withValues(
                    alpha: 0.5 * (isConnecting ? 1.0 : _pulseController.value),
                  ),
                  blurRadius: 50,
                  spreadRadius: 20,
                ),
                BoxShadow(
                  color: glowColor.withValues(alpha: 0.25),
                  blurRadius: 100,
                  spreadRadius: 40,
                ),
              ],
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 600),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  isOnline
                      ? Icons.shield_rounded
                      : Icons.power_settings_new_rounded,
                  key: ValueKey(isOnline),
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ),
          ).animate(
            effects: [
              if (isConnecting)
                ShakeEffect(duration: 500.ms, offset: const Offset(8, 0)),
            ],
          ),
    );
  }

  Widget _buildInnerRing(bool isOnline, NeosTheme neos) {
    final baseColor = isOnline ? neos.iceBlue : neos.electricPurple;

    return AnimatedBuilder(
      animation: _reactorController,
      builder: (_, __) => Transform.rotate(
        angle: -_reactorController.value * 3 * math.pi,
        child: Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: baseColor.withValues(alpha: 0.4),
              width: 2,
            ),
          ),
          child: CustomPaint(
            painter: InnerRingPainter(
              color: baseColor,
              progress: _reactorController.value,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoreParticle(int index, bool isOnline, NeosTheme neos) {
    final baseColor = isOnline ? neos.iceBlue : neos.electricPurple;
    final angle = (index / 12) * 2 * math.pi;
    final radius =
        58.0 +
        18 * math.sin(_reactorController.value * 2 * math.pi + index * 0.5);
    final dx =
        radius * math.cos(angle + _reactorController.value * 1.5 * math.pi);
    final dy =
        radius * math.sin(angle + _reactorController.value * 1.5 * math.pi);

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (_, __) => Transform.translate(
        offset: Offset(dx, dy),
        child: Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: baseColor.withValues(alpha: 0.9 * _pulseController.value),
            boxShadow: [
              BoxShadow(
                color: baseColor.withValues(
                  alpha: 0.7 * _pulseController.value,
                ),
                blurRadius: 10,
                spreadRadius: 3,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // MARK: - Top Panel

  Widget _buildTopPanel(NeosTheme neos) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 16,
        20,
        0,
      ),
      child: BlocBuilder<VPNBloc, VPNState>(
        builder: (context, state) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Статус защиты
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _buildStatusIndicator(state, neos),
              ),
            ),

            // Текущий сервер
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _buildServerSelector(state, neos),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIndicator(VPNState state, NeosTheme neos) {
    final isOnline = state.isConnected;
    final isConnecting = state.isConnecting;

    Color statusColor;
    String statusText;
    String statusSubtext;

    if (isOnline) {
      statusColor = neos.iceBlue;
      statusText = tr('ЗАЩИЩЁНО', 'PROTECTED');
      statusSubtext = tr('КАНАЛ АКТИВЕН', 'CHANNEL ACTIVE');
    } else if (isConnecting) {
      statusColor = neos.electricPurple;
      statusText = tr('ПОДКЛЮЧЕНИЕ...', 'CONNECTING…');
      statusSubtext = tr('ЗАПУСК VPN', 'STARTING VPN');
    } else {
      statusColor = neos.signalRed;
      statusText = tr('НЕ ЗАЩИЩЁНО', 'UNPROTECTED');
      statusSubtext = tr('IP АДРЕС ВИДЕН В СЕТИ', 'IP ADDRESS VISIBLE');
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.5),
          width: 1.5,
        ),
        gradient: LinearGradient(
          colors: [statusColor.withValues(alpha: 0.1), Colors.transparent],
        ),
        boxShadow: [
          if (isOnline)
            BoxShadow(
              color: neos.iceBlue.withValues(alpha: 0.25),
              blurRadius: 25,
              spreadRadius: 3,
            ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Пульсирующая точка статуса
          AnimatedBuilder(
            animation: _pulseController,
            builder: (_, __) => Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: statusColor,
                boxShadow: [
                  BoxShadow(
                    color: statusColor.withValues(
                      alpha: 0.8 * _pulseController.value,
                    ),
                    blurRadius: 14,
                    spreadRadius: 5,
                  ),
                ],
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                statusText,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.8,
                  fontFamily: 'JetBrainsMono',
                ),
              ),
              Text(
                statusSubtext,
                style: TextStyle(
                  color: neos.coldSilverMuted,
                  fontSize: 8,
                  letterSpacing: 0.8,
                  fontFamily: 'JetBrainsMono',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildServerSelector(VPNState state, NeosTheme neos) {
    final server = state.isConnected
        ? state.currentServer ?? state.selectedServer
        : state.selectedServer;

    return GestureDetector(
      onTap: _openProfiles,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
          gradient: LinearGradient(
            colors: [
              neos.graphite900.withValues(alpha: 0.95),
              neos.voidBlack.withValues(alpha: 0.95),
            ],
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (server != null) ...[
              Text('☰', style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  server.endpoint.isEmpty ? server.name : server.endpoint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: neos.coldSilver,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'SpaceGrotesk',
                  ),
                ),
              ),
            ] else ...[
              Icon(Icons.location_on_outlined, color: neos.iceBlue, size: 18),
              const SizedBox(width: 8),
              Text(
                tr('ПРОФИЛИ', 'PROFILES'),
                style: TextStyle(
                  color: neos.iceBlue,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'SpaceGrotesk',
                ),
              ),
            ],
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              color: neos.coldSilverMuted,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  // MARK: - Bottom Panel

  bool _resetting = false;
  Future<void> _settings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xff101119),
      useSafeArea: true,
      builder: (sheet) => ValueListenableBuilder<int>(
        valueListenable: appearance,
        builder: (_, rev, child) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr('Настройки', 'Settings'),
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheet),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (defaultTargetPlatform == TargetPlatform.iOS)
                  const ProtocolSettings(),
                Text(tr('Язык', 'Language')),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Русский')),
                    ButtonSegment(value: true, label: Text('English')),
                  ],
                  selected: {english},
                  onSelectionChanged: (v) => changeAppearance(en: v.first),
                ),
                const SizedBox(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Игровой режим', 'Game mode')),
                  subtitle: Text(
                    tr('Змейка под порталом', 'Snake below the portal'),
                  ),
                  value: gameMode,
                  onChanged: (v) => changeAppearance(game: v),
                ),
                const MotionPicker(),
                Text(tr('Тема оформления', 'Appearance theme')),
                const SizedBox(height: 12),
                PortalThemes(key: ValueKey(rev)),
                const SizedBox(height: 16),
                const Divider(),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(sheet);
                    _reset();
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: Text(tr('Полный сброс', 'Full reset')),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xffff7588),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Сбросить НЕОСЬ?', 'Reset НЕОСЬ?')),
        content: Text(
          tr(
            'VPN отключится. На этом iPhone будут удалены настройки, ключи, привязка и все профили НЕОСЬ. Для восстановления нужен новый профиль. Записи на сервере останутся.',
            'This disconnects VPN and erases local settings, keys, pairing and all НЕОСЬ profiles. You will need a new profile. Server records will remain.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Отмена', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              tr('Удалить всё', 'Erase all'),
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final bloc = context.read<VPNBloc>();
    if (_inbox.busy || bloc.state.isConnecting) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Дождитесь завершения подключения и повторите',
              'Wait for the connection to finish and retry',
            ),
          ),
        ),
      );
      return;
    }
    setState(() => _resetting = true);
    try {
      if (await const MethodChannel('neos/reset').invokeMethod<bool>('clear') !=
          true) {
        throw StateError('reset');
      }
      await VPNService.removeProfile();
      await const FlutterSecureStorage().deleteAll();
      if (!await (await SharedPreferences.getInstance()).clear()) {
        throw StateError('preferences');
      }
      _inbox = PhoneProfiles();
      bloc.add(VPNLocalReset());
      english = false;
      palette = 0;
      gameMode = true;
      portalMotion = skyMotion = skyColor = 0;
      appearance.value++;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Настройки и профили НЕОСЬ удалены')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Сброс не завершён. Отключите VPN и повторите.',
                'Reset incomplete. Disconnect VPN and try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  Widget _buildBottomPanel(NeosTheme neos) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: SafeArea(
      top: false,
      child: BlocBuilder<VPNBloc, VPNState>(
        builder: (context, state) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (state.error != null) _buildErrorBanner(state, neos),
            Row(
              children: [
                const SizedBox(width: 48),
                Expanded(
                  child: Text(
                    state.isConnecting
                        ? tr('Подключение…', 'Connecting…')
                        : state.isConnected
                        ? (_showConnectionConfirmed
                              ? tr('Защита включена', 'Protection enabled')
                              : tr(
                                  'Нажмите на щит для отключения',
                                  'Tap the shield to disconnect',
                                ))
                        : tr(
                            'Нажмите на ядро для подключения',
                            'Tap the core to connect',
                          ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: state.isConnected ? neos.iceBlue : neos.coldSilver,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('settings'),
                  tooltip: tr('Настройки', 'Settings'),
                  onPressed: _settings,
                  icon: Icon(Icons.tune_rounded, color: neos.iceBlue),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildErrorBanner(VPNState state, NeosTheme neos) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: neos.signalRed.withValues(alpha: 0.3),
          width: 1,
        ),
        gradient: LinearGradient(
          colors: [
            neos.signalRed.withValues(alpha: 0.1),
            neos.signalRed.withValues(alpha: 0.04),
          ],
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: neos.signalRed, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              english
                  ? 'VPN connection failed. Check your profile.'
                  : state.error ?? 'Ошибка VPN',
              style: TextStyle(
                color: neos.signalRed,
                fontSize: 12,
                fontFamily: 'SpaceGrotesk',
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              if (state.selectedServer == null) {
                _openProfiles();
              } else {
                context.read<VPNBloc>().add(VPNConnect());
              }
            },
            child: Text(
              tr('ПОВТОРИТЬ', 'RETRY'),
              style: TextStyle(
                color: neos.signalRed,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFamily: 'SpaceGrotesk',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // MARK: - Connection Wave Animation

  Widget _buildConnectionWave(NeosTheme neos) {
    return AnimatedBuilder(
      animation: _connectionWaveController,
      builder: (_, __) {
        if (_connectionWaveController.value == 0) {
          return const SizedBox.shrink();
        }

        return Center(
          child: Opacity(
            opacity: 1.0 - _connectionWaveController.value,
            child: Transform.scale(
              scale: 0.5 + _connectionWaveController.value * 2.5,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: neos.iceBlue.withValues(
                      alpha: 0.8 * (1.0 - _connectionWaveController.value),
                    ),
                    width: 3,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // MARK: - Connection Confirmed Overlay

  // MARK: - Helpers

  bool get _isOnline => context.read<VPNBloc>().state.isConnected;
  bool get _isConnecting => context.read<VPNBloc>().state.isConnecting;
  VPNServer? get _currentServer => context.read<VPNBloc>().state.currentServer;
  List<VPNServer> get _currentServers => context.read<VPNBloc>().state.servers;
}
