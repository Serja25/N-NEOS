import 'dart:ui' show ImageFilter;

import '../../data/country_names.dart';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

import 'apple_settings.dart';
import 'app_update.dart';
import 'update_alerts.dart';

import 'package:package_info_plus/package_info_plus.dart';

import 'island_comets.dart';
import 'portal_game.dart';
import 'mini_games.dart';
import 'portal_motion.dart';
import 'protection_sphere.dart';

import 'package:neos/core/appearance.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:io' show InternetAddress;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/theme/app_theme.dart';
import 'package:neos/core/widgets/first_launch_splash.dart';

import '../../data/vpn_service.dart';
import '../../data/phone_profiles.dart';
import 'phone_profiles_screen.dart';
import 'server_picker.dart';
import '../bloc/vpn_bloc.dart';
import 'reactor_painters.dart';

import 'wireguard_qr_scanner_screen.dart';

/// Главный экран НЕОСЬ с энергетическим порталом и голографической картой
class ReactorHomeScreen extends StatefulWidget {
  const ReactorHomeScreen({super.key});

  @override
  State<ReactorHomeScreen> createState() => _ReactorHomeScreenState();
}

class _ReactorHomeScreenState extends State<ReactorHomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final _onlineIsland = ValueNotifier(false);
  var _inbox = PhoneProfiles();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    VPNService.setForeground(state == AppLifecycleState.resumed);
    if (state == AppLifecycleState.resumed) {
      unawaited(VPNService.getStatus());
      unawaited(_syncPhone());
    }
  }

  final _alerts = UpdateAlerts();
  Future<void>? _ready;
  bool _updateOpen = false;
  Future<void> _openUpdate() async {
    if (!mounted || _updateOpen) return;
    _updateOpen = true;
    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            tr('Обновление приложения', 'App update'),
            style: const TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(child: AppUpdate(inbox: _inbox)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr('Закрыть', 'Close')),
            ),
          ],
        ),
      );
    } finally {
      _updateOpen = false;
    }
  }

  bool _newsOpen = false;
  Future<void> _news31({bool tapped = false}) async {
    if (_newsOpen || !mounted) return;
    _newsOpen = true;
    try {
      await _ready;
      final info = await PackageInfo.fromPlatform();
      if (info.buildNumber != '31') return;
      final prefs = await SharedPreferences.getInstance();
      const key = 'neos.news.seen.31';
      if (!tapped && prefs.getBool(key) == true) return;
      if (!mounted ||
          _updateOpen ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      final title = tr('Что нового в НЕОСЬ · 31', 'What’s new in NEOS · 31');
      final message = tr(
        'Новая иконка, меньше работы при запуске и в фоне.',
        'New icon, less work at startup and in the background.',
      );
      final details = tr(
        'Проверка статуса на экране приостанавливается в фоне и возобновляется при возвращении. Подключение VPN сохраняется.',
        'Status polling pauses in the background and resumes on return. This does not stop the VPN.',
      );
      if (!tapped) unawaited(_alerts.installed(title, message));
      final shown = showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Text([message, details].join('\n\n')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr('Понятно', 'Got it')),
            ),
          ],
        ),
      );
      await prefs.setBool(key, true);
      await shown;
    } catch (_) {
      /* Optional release notes never block connection. */
    } finally {
      _newsOpen = false;
    }
  }

  int? _offeredBuild;
  Future<void> _syncPhone() async {
    if (_inbox.busy || _resetting || _removing) return;
    await _inbox.sync();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final update = _inbox.appUpdate;
    if ((defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS) &&
        update != null &&
        update['build'] != _offeredBuild) {
      try {
        final installed = int.parse(
          (await PackageInfo.fromPlatform()).buildNumber,
        );
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        if (validUpdate(update, installed)) {
          _offeredBuild = update['build'];
          unawaited(
            _ready?.then(
              (_) => _alerts.show(update['build'], update['version']),
            ),
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr('Доступно обновление НЕОСЬ', 'NEOS update available'),
              ),
              action: SnackBarAction(
                label: tr('Открыть', 'Open'),
                onPressed: _openUpdate,
              ),
            ),
          );
        }
      } catch (_) {
        /* Optional metadata must not interrupt profile sync. */
      }
    }
    if (_inbox.hasNewProfiles) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Доступны профили НЕОСЬ', 'New НЕОСЬ profiles')),
          action: SnackBarAction(
            label: tr('Открыть', 'Open'),
            onPressed: _settings,
          ),
        ),
      );
    }
  }

  late Future<String?> _preferred = VPNService.preferredProtocol();
  void _reloadProtocol() {
    if (mounted) {
      final next = VPNService.preferredProtocol();
      setState(() {
        _preferred = next;
      });
    }
  }

  Future<void> _pickServer() async {
    final result = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: const Color(0x42030812),
      builder: (_) => ServerPicker(
        _inbox,
        onRemove: (request, report) => _removeProfile(request, report: report),
      ),
    );
    if (!mounted) return;
    if (result == ProfileAction.manage) return _openProfiles();
    await _applyProfile(result);
  }

  bool _removing = false;
  Future<void> _removeProfile(
    Object request, {
    ValueChanged<String>? report,
  }) async {
    if (_removing) return;
    final bloc = context.read<VPNBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final panel = request is RevokeProfile ? request.profile : null;
    String? config;
    if (panel != null) {
      try {
        config = _inbox.configuration(panel);
      } catch (_) {
        /* Revoke by profile ID even if the cached config is damaged. */
      }
    } else {
      config = (request as RemoveLocal).profile;
    }
    final endpoint =
        panel?['endpoint']?.toString() ??
        VPNService.profileLabel(config ?? '') ??
        '';
    final stop = bloc.state.isConnected || bloc.state.isConnecting;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          panel == null
              ? tr('Удалить с телефона?', 'Remove from phone?')
              : tr('Отозвать доступ?', 'Revoke access?'),
        ),
        content: Text(
          [
            endpoint,
            if (stop) tr('VPN будет отключён.', 'VPN will disconnect.'),
            if (panel != null)
              tr(
                'Профиль будет удалён с телефона. Если узел выключен, панель повторит отзыв после его включения.',
                'The profile will be removed from this phone. The panel will retry revocation when the server is online.',
              )
            else
              tr(
                'Удалится локальная копия. Доступ на сервере останется действующим.',
                'Only the local copy will be removed. Server access will remain active.',
              ),
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Отмена', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              panel == null
                  ? tr('Удалить', 'Remove')
                  : tr('Отозвать', 'Revoke'),
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _removing) return;
    _removing = true;
    var revoked = false;
    var queued = false;
    void message(String text) {
      if (report != null) {
        report(text);
        return;
      }
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(text)));
    }

    try {
      if (bloc.state.isConnected || bloc.state.isConnecting) {
        if (!stop || !await VPNService.disconnect()) {
          message(tr('Сначала отключите VPN.', 'Disconnect VPN first.'));
          return;
        }
      }
      if (panel != null) {
        queued = await _inbox.revoke(panel['id'] as String);
        revoked = true;
      }
      final cleared = config != null && await VPNService.forgetRevoked(config);
      if (!mounted) return;
      if (cleared) bloc.add(VPNLocalReset());
      _reloadProtocol();
      message(
        panel == null
            ? tr('Профиль удалён с телефона', 'Profile removed from phone')
            : queued
            ? tr(
                'Профиль удалён с телефона. Отзыв на узле ожидает подтверждения.',
                'Removed from phone. Server revocation pending.',
              )
            : tr('Доступ отозван', 'Access revoked'),
      );
    } catch (error) {
      message(
        revoked
            ? tr(
                'Запрос принят. Обновите список.',
                'Request accepted. Refresh the list.',
              )
            : panel == null
            ? tr(
                'Не удалось удалить локальный профиль.',
                'Could not remove local profile.',
              )
            : PhoneProfiles.revokeError(error),
      );
    } finally {
      _removing = false;
    }
  }

  Future<void> _openProfiles() async {
    unawaited(_syncPhone());
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute(builder: (_) => PhoneProfilesScreen(inbox: _inbox)),
    );
    if (!mounted) return;
    if (result == ProfileMenuAction.reset) return _reset();
    await _applyProfile(result);
  }

  Future<void> _applyProfile(Object? result) async {
    if (result is RevokeProfile || result is RemoveLocal) {
      return _removeProfile(result!);
    }
    if (result is! String || _removing) return;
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
    try {
      final server = await VPNService.importProfile(result, fromPanel: true);
      _reloadProtocol();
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
  bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  Timer? _confirmationTimer;

  @override
  void initState() {
    super.initState();
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      _ready = _alerts.start(
        _openUpdate,
        news: () => unawaited(_news31(tapped: true)),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_news31()));
    }
    WidgetsBinding.instance.addObserver(this);
    VPNService.setForeground(
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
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
    _alerts.active = false;
    _onlineIsland.dispose();
    _reactorController.dispose();
    _pulseController.dispose();
    _particleController.dispose();
    _scanlineController.dispose();
    _connectionWaveController.dispose();
    _confirmationTimer?.cancel();
    super.dispose();
  }

  int? _lastConnectTapMs;

  void _onConnectPressed(BuildContext context, VPNState state) {
    if (_removing) return;
    if (state.isConnected) {
      context.read<VPNBloc>().add(VPNDisconnect());
    } else if (!state.isConnecting) {
      if (state.selectedServer == null) {
        _settings();
      } else {
        if (_isIos) {
          _lastConnectTapMs = DateTime.now().millisecondsSinceEpoch;
        }
        _triggerConnectionAnimation();
        context.read<VPNBloc>().add(VPNConnect());
      }
    }
  }

  Future<void> _scanServerProfile() async {
    final bloc = context.read<VPNBloc>();
    if (bloc.state.isConnected || bloc.state.isConnecting) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Сначала отключите VPN.', 'Disconnect VPN first.')),
        ),
      );
      return;
    }
    final scanned = await Navigator.of(context).push<VpnQrProfile>(
      MaterialPageRoute<VpnQrProfile>(
        builder: (_) => const WireGuardQrScannerScreen(),
      ),
    );
    if (!mounted ||
        scanned == null ||
        bloc.state.isConnected ||
        bloc.state.isConnecting) {
      return;
    }

    try {
      final profile = scanned.profile;
      if (scanned.awg) {
        if (defaultTargetPlatform != TargetPlatform.iOS &&
            defaultTargetPlatform != TargetPlatform.android) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr(
                  'QR распознан: AWG. Подключение AWG доступно на iOS и Android.',
                  'AWG QR recognized. AWG connections are supported on iOS and Android.',
                ),
              ),
            ),
          );
          return;
        }
        final mode = await VPNService.protocolMode();
        if (!mounted) return;
        final canPair =
            mode != 'missing' &&
            mode != 'standalone' &&
            !scanned.raw.startsWith('NEOS-AWG-1:');
        final choice = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(tr('QR-код AWG', 'AWG QR code')),
            content: Text(
              tr(
                'Добавьте отдельный профиль или привяжите AWG к текущему WG того же сервера.',
                'Add a standalone profile or pair AWG with the current WG profile for the same server.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(tr('Отмена', 'Cancel')),
              ),
              if (canPair)
                TextButton(
                  onPressed: () => Navigator.pop(context, 'pair'),
                  child: Text(tr('Привязать к WG', 'Pair with WG')),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'standalone'),
                child: Text(tr('Отдельный профиль', 'Standalone profile')),
              ),
            ],
          ),
        );
        if (!mounted ||
            choice == null ||
            bloc.state.isConnected ||
            bloc.state.isConnecting) {
          return;
        }
        if (choice == 'pair') {
          await VPNService.setProtocol('auto', qr: scanned.raw);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(tr('AWG привязан к WG.', 'AWG paired with WG.')),
            ),
          );
          return;
        }
      } else {
        _inbox.message = null;
        final accepted = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) =>
                PhoneProfilesScreen(inbox: _inbox, qrProfile: profile),
          ),
        );
        if (!mounted ||
            accepted != true ||
            bloc.state.isConnected ||
            bloc.state.isConnecting) {
          return;
        }
      }
      final server = await VPNService.importProfile(profile);
      _reloadProtocol();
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
          if (!state.isConnected) {
            _onlineIsland.value = false;
          }
          if (state.isConnected && !_showConnectionConfirmed) {
            _showConnectionSuccess();
          }
        },
        child: Scaffold(
          backgroundColor: neos.voidBlack,
          body: _VpnStartMotionScope(
            showCancel: _isIos,
            child: Stack(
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
                  RepaintBoundary(child: _buildBackground(neos)),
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
                                  child: MiniGames(),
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
                if (defaultTargetPlatform == TargetPlatform.iOS)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IslandComets(
                      online: _onlineIsland,
                      first: neos.iceBlue,
                      second: neos.electricPurple,
                    ),
                  ),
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
      ),
    );
  }

  // MARK: - Background

  Widget _buildBackground(NeosTheme neos) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: ScanlinePainter.live(_scanlineController),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(
            painter: ParticlePainter.live(_particleController),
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
      child: IgnorePointer(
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
                onReachability: (ok) => _onlineIsland.value = ok,
                clock: _reactorController,
                first: neos.iceBlue,
                second: neos.electricPurple,
              ),
            ),
          ),
          FirstLaunchPortalAnchor(
            child: IgnorePointer(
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
    return BlocBuilder<VPNBloc, VPNState>(
      buildWhen: (previous, next) => previous.status != next.status,
      builder: (_, state) => RepaintBoundary(
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (int i = 0; i < 3; i++)
              _buildOrbitRing(i, state.isConnected, state.isConnecting, neos),
            _buildMagneticField(state.isConnected, neos),
            _buildCore(state.isConnected, state.isConnecting, neos),
            _buildInnerRing(state.isConnected, neos),
            IgnorePointer(
              child: CustomPaint(
                size: const Size.square(180),
                painter: PortalDots(
                  _reactorController,
                  _pulseController,
                  state.isConnected ? neos.iceBlue : neos.electricPurple,
                ),
              ),
            ),
          ],
        ),
      ),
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

  // MARK: - Top Panel

  Widget _buildTopPanel(NeosTheme neos) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 16,
        20,
        0,
      ),
      child: ListenableBuilder(
        listenable: _inbox,
        builder: (context, child) => BlocBuilder<VPNBloc, VPNState>(
          builder: (context, state) => Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Semantics(
                button: true,
                label: tr('Выбор сервера', 'Select server'),
                child: GestureDetector(
                  key: const Key('server-picker'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _pickServer,
                  child: _buildStatusIndicator(state, neos),
                ),
              ),
            ),
          ),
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

    final server = isOnline
        ? state.currentServer ?? state.selectedServer
        : state.selectedServer;
    final savedLocation = server == null
        ? null
        : _inbox.locationForServer(server.endpoint, server.publicKey);
    final manual = _inbox.overrideFor(server?.endpoint ?? '');
    final countryCode =
        manual ??
        ((savedLocation?.code ?? '').isNotEmpty
            ? savedLocation!.code
            : server?.country.trim() ?? '');
    final countryName = manual != null
        ? countryNames[manual]![english ? 1 : 0]
        : ((savedLocation?.country ?? '').isNotEmpty
              ? savedLocation!.country
              : server?.countryName.trim() ?? '');
    final endpoint = server?.endpoint.trim() ?? '';
    final endpointHost = Uri.tryParse('vpn://$endpoint')?.host ?? '';
    final radius = BorderRadius.circular(24);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: const Color(0x50ffffff), width: .8),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0x80485870), Color(0x9910182a)],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ServerFlag(server == null ? null : countryCode),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: statusColor,
                        border: Border.all(
                          width: 2,
                          color: const Color(0xff223044),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 13),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (server != null)
                    Text(
                      countryCode.isEmpty && countryName.isEmpty
                          ? tr('СТРАНА НЕИЗВЕСТНА', 'COUNTRY UNKNOWN')
                          : [
                              countryName,
                              countryCode,
                            ].where((value) => value.isNotEmpty).join(' · '),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  FutureBuilder<String?>(
                    future: _preferred,
                    builder: (context, pref) {
                      final live = state.activeProtocol?.toUpperCase();
                      final mode = isOnline
                          ? (live == 'WG' || live == 'AWG' ? live : null)
                          : server == null
                          ? null
                          : pref.data ??
                                (server.name.startsWith('AWG ·')
                                    ? 'AWG'
                                    : 'WG');
                      return Text(
                        mode == null ? statusText : '$mode · $statusText',
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .45,
                        ),
                      );
                    },
                  ),
                  Text(
                    endpointHost.isEmpty
                        ? statusSubtext
                        : InternetAddress.tryParse(endpointHost) != null
                        ? tr(
                            'IP сервера: $endpointHost',
                            'Server IP: $endpointHost',
                          )
                        : tr('Сервер: $endpointHost', 'Server: $endpointHost'),
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      letterSpacing: .1,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              const CircleAvatar(
                radius: 13,
                backgroundColor: Color(0x21ffffff),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // MARK: - Bottom Panel

  bool _resetting = false;
  Future<void> _settings() async {
    final tap = _lastConnectTapMs;
    final timing = tap == null ? null : _readStartTiming(tap);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AppleSettings(
          startTiming: timing,
          inbox: _inbox,
          onProfiles: _openProfiles,
          onScan: _scanServerProfile,
        ),
      ),
    );
    _reloadProtocol();
  }

  Future<String?> _readStartTiming(int tap) async {
    try {
      final metrics = await const MethodChannel('flutter_wireguard_tunnel')
          .invokeMapMethod<String, int>('neosStartTiming');
      final received = metrics?['received'];
      if (received == null || received < tap) return null;
      final before = metrics?['before'];
      final call = metrics?['call'];
      return 'Tap → iOS: ${received - tap} ms · '
          'iOS → start: ${before ?? "?"} ms · startVPN: ${call ?? "?"} ms';
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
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
      selectedGame = 0;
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
                IconButton.filled(
                  key: const Key('settings'),
                  tooltip: tr('Настройки', 'Settings'),
                  onPressed: _settings,
                  style: IconButton.styleFrom(
                    backgroundColor: neos.graphite800,
                    foregroundColor: neos.coldSilver,
                    shape: const CircleBorder(),
                    side: BorderSide(
                      color: neos.coldSilver.withValues(alpha: .16),
                    ),
                    fixedSize: const Size.square(44),
                    minimumSize: const Size.square(44),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 22),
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
                  ? switch (state.error) {
                      VPNState.stopError => 'Could not disconnect VPN.',
                      VPNState.demandError => 'Auto-connect is unavailable.',
                      _ => 'VPN connection failed. Check your profile.',
                    }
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
              if (state.error == VPNState.stopError) {
                context.read<VPNBloc>().add(VPNDisconnect());
              } else if (state.error == VPNState.demandError ||
                  state.selectedServer == null) {
                _settings();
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
            key: const Key('vpn-start-wave'),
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

/// Keep the portal animated while the system prepares the tunnel.
class _VpnStartMotionScope extends StatelessWidget {
  const _VpnStartMotionScope({required this.showCancel, required this.child});

  final bool showCancel;
  final Widget child;

  @override
  Widget build(BuildContext context) => BlocSelector<VPNBloc, VPNState, bool>(
    selector: (state) => showCancel && state.isConnecting,
    builder: (context, connecting) => Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (connecting)
          SafeArea(
            child: Align(
              alignment: const Alignment(0, 0.55),
              child: FilledButton.icon(
                onPressed: () => context.read<VPNBloc>().add(VPNDisconnect()),
                icon: const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                label: Text(tr('Отменить подключение', 'Cancel connection')),
              ),
            ),
          ),
      ],
    ),
  );
}
