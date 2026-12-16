import 'package:neos/core/appearance.dart';

import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../data/vpn_service.dart';
import '../bloc/vpn_bloc.dart';
import 'reactor_painters.dart';

/// Интерактивная карта VPN-серверов с голографическим миром
class ServerMapScreen extends StatefulWidget {
  const ServerMapScreen({super.key});

  @override
  State<ServerMapScreen> createState() => _ServerMapScreenState();
}

class _ServerMapScreenState extends State<ServerMapScreen>
    with TickerProviderStateMixin {
  late final AnimationController _globeController;
  late final AnimationController _pulseController;
  late final AnimationController _selectionController;
  late final AnimationController _particleController;

  VPNServer? _selectedServer;
  bool _showServerDetail = false;
  double _mapScale = 1.0;
  Offset _mapOffset = Offset.zero;

  @override
  void initState() {
    super.initState();
    _globeController = AnimationController(
      duration: const Duration(seconds: 30),
      vsync: this,
    )..repeat();

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);

    _particleController = AnimationController(
      duration: const Duration(seconds: 15),
      vsync: this,
    )..repeat();

    _selectionController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _globeController.dispose();
    _pulseController.dispose();
    _particleController.dispose();
    _selectionController.dispose();
    super.dispose();
  }

  void _onServerTap(VPNServer server) {
    setState(() {
      _selectedServer = server;
      _showServerDetail = true;
    });
    _selectionController.forward(from: 0);
    HapticFeedback.lightImpact();
  }

  void _onConnectToServer(VPNServer server) {
    context.read<VPNBloc>().add(VPNServerSelected(server));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return BlocBuilder<VPNBloc, VPNState>(
      builder: (context, state) => Scaffold(
        backgroundColor: neos.voidBlack,
        body: Stack(
          children: [
            // Фон
            _buildBackground(neos),

            // Голографический глобус
            _buildGlobeView(state, neos),

            // Верхняя панель
            _buildTopBar(state, neos),

            // Панель выбранного сервера
            if (_showServerDetail && _selectedServer != null)
              _buildServerDetailPanel(_selectedServer!, state, neos),

            // Список серверов (снизу)
            _buildServerList(state, neos),

            // Частицы
            _buildParticles(neos),
          ],
        ),
      ),
    );
  }

  // MARK: - Background

  Widget _buildBackground(NeosTheme neos) {
    return Stack(
      children: [
        // Градиентный фон
        Container(decoration: BoxDecoration(gradient: neos.gradientCore)),

        // Сканлайны
        AnimatedBuilder(
          animation: _particleController,
          builder: (_, __) => CustomPaint(
            size: Size.infinite,
            painter: ScanlinePainter(_particleController.value),
          ),
        ),

        // Угловые HUD скобки
        CustomPaint(painter: _HUDBracketsPainter(neos), size: Size.infinite),
      ],
    );
  }

  // MARK: - Globe View

  Widget _buildGlobeView(VPNState state, NeosTheme neos) {
    return Center(
      child: GestureDetector(
        onScaleStart: (d) => {},
        onScaleUpdate: (details) {
          setState(() {
            _mapScale = (_mapScale * details.scale).clamp(0.8, 3.0);
            _mapOffset += details.focalPointDelta / _mapScale;
          });
        },
        onTapDown: (details) => _checkServerHit(details.localPosition, state),
        child: AnimatedBuilder(
          animation: Listenable.merge([_globeController, _pulseController]),
          builder: (_, __) => Transform.translate(
            offset: _mapOffset,
            child: Transform.scale(
              scale: _mapScale,
              child: SizedBox(
                width: 320,
                height: 320,
                child: CustomPaint(
                  painter: _GlobePainter(
                    globeRotation: _globeController,
                    pulseAnimation: _pulseController,
                    servers: state.servers,
                    currentServer: state.currentServer,
                    selectedServer: _selectedServer,
                    onServerTap: _onServerTap,
                    theme: neos,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _checkServerHit(Offset localPos, VPNState state) {
    // Simplified hit testing - in reality would need proper coordinate conversion
    final center = Offset(160, 160);
    final radius = 140.0;

    for (final server in state.servers) {
      final x = center.dx + radius * (server.longitude / 180);
      final y = center.dy - radius * (server.latitude / 90) * 0.9;

      final distance = (localPos - Offset(x, y)).distance;
      if (distance < 20) {
        _onServerTap(server);
        break;
      }
    }
  }

  // MARK: - Top Bar

  Widget _buildTopBar(VPNState state, NeosTheme neos) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      left: 16,
      right: 16,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Кнопка назад
          NeosIconButton(
            icon: Icons.chevron_left_rounded,
            onPressed: () => Navigator.pop(context),
            size: 22,
            color: neos.iceBlue,
            backgroundColor: neos.graphite800,
            borderRadius: 12,
          ),

          // Заголовок
          Column(
            children: [
              Text(
                tr('КАРТА СЕРВЕРОВ', 'SERVER MAP'),
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  color: neos.iceBlue,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              Text(
                tr(
                  '${state.servers.length} серверов • ${state.servers.where((s) => s.loadPercent < 50).length} доступно',
                  '${state.servers.length} servers • ${state.servers.where((s) => s.loadPercent < 50).length} available',
                ),
                style: TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  color: neos.coldSilverMuted,
                  fontSize: 9,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),

          // Фильтр
          NeosIconButton(
            icon: Icons.filter_list_rounded,
            onPressed: () => _showFilterSheet(neos),
            size: 22,
            color: neos.iceBlue,
            backgroundColor: neos.graphite800,
            borderRadius: 12,
          ),
        ],
      ),
    );
  }

  // MARK: - Server Detail Panel

  Widget _buildServerDetailPanel(
    VPNServer server,
    VPNState state,
    NeosTheme neos,
  ) {
    final isCurrent = state.currentServer?.id == server.id;
    final isConnecting = state.isConnecting && isCurrent;
    final loadPercent = server.loadPercent;

    Color loadColor = _getLoadColor(loadPercent, neos);

    return Positioned(
      top: MediaQuery.of(context).padding.top + 80,
      left: 16,
      right: 16,
      child: AnimatedBuilder(
        animation: _selectionController,
        builder: (_, __) => Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateX((1 - _selectionController.value) * 0.3)
            ..scaleByDouble(
              0.9 + 0.1 * _selectionController.value,
              0.9 + 0.1 * _selectionController.value,
              0.9 + 0.1 * _selectionController.value,
              1.0,
            ),
          child: Opacity(
            opacity: _selectionController.value,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(neos.radiusXl),
                border: Border.all(
                  color: loadColor.withValues(alpha: 0.4),
                  width: 1.5,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    neos.graphite900.withValues(alpha: 0.95),
                    neos.graphite800.withValues(alpha: 0.95),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: loadColor.withValues(alpha: 0.2),
                    blurRadius: 30,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Text(
                        server.flagEmoji,
                        style: const TextStyle(fontSize: 28),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              server.name,
                              style: TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                color: neos.coldSilver,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              '${server.countryName} • ${server.city ?? ""}',
                              style: TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                color: neos.coldSilverMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Статус загрузки
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(neos.radiusMd),
                          color: loadColor.withValues(alpha: 0.15),
                          border: Border.all(
                            color: loadColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: loadColor,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tr(
                                '${loadPercent.toInt()}% загрузки',
                                '${loadPercent.toInt()}% load',
                              ),
                              style: TextStyle(
                                fontFamily: 'JetBrainsMono',
                                color: loadColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Статистика
                  Row(
                    children: [
                      _expandableStat(
                        tr('ПИНГ', 'PING'),
                        tr(
                          '${30 + (loadPercent * 0.5).toInt()} мс',
                          '${30 + (loadPercent * 0.5).toInt()} ms',
                        ),
                        Icons.speed_rounded,
                        neos,
                      ),
                      _expandableStat(
                        tr('СКОРОСТЬ', 'SPEED'),
                        tr(
                          '${100 - (loadPercent * 0.8).toInt()} Мбит/с',
                          '${100 - (loadPercent * 0.8).toInt()} Mbps',
                        ),
                        Icons.download_rounded,
                        neos,
                      ),
                      _expandableStat(
                        tr('ПРОТОКОЛ', 'PROTOCOL'),
                        'WireGuard',
                        Icons.security_rounded,
                        neos,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Кнопка подключения
                  SizedBox(
                    width: double.infinity,
                    child: NeosPrimaryButton(
                      text: isCurrent
                          ? tr('ОТКЛЮЧИТЬ', 'DISCONNECT')
                          : isConnecting
                          ? tr('ПОДКЛЮЧЕНИЕ...', 'CONNECTING…')
                          : tr('ПОДКЛЮЧИТЬСЯ', 'CONNECT'),
                      isLoading: isConnecting,
                      onPressed: isConnecting
                          ? null
                          : () => _onConnectToServer(server),
                      height: 52,
                      borderRadius: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _expandableStat(
    String label,
    String value,
    IconData icon,
    NeosTheme neos,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(neos.radiusMd),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          color: neos.voidBlack.withValues(alpha: 0.8),
        ),
        child: Column(
          children: [
            Icon(icon, color: neos.electricPurple, size: 18),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                color: neos.iceBlue,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: neos.coldSilverMuted,
                fontSize: 8,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MARK: - Server List

  Widget _buildServerList(VPNState state, NeosTheme neos) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              neos.voidBlack.withValues(alpha: 0.95),
              neos.voidBlack,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    tr('ВСЕ СЕРВЕРА', 'ALL SERVERS'),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      color: neos.iceBlue,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Text(
                    tr(
                      '${state.servers.length} локаций',
                      '${state.servers.length} locations',
                    ),
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      color: neos.coldSilverMuted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: state.servers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, index) => _NeosServerListCard(
                  server: state.servers[index],
                  isSelected: _selectedServer?.id == state.servers[index].id,
                  isCurrent: state.currentServer?.id == state.servers[index].id,
                  onTap: () => _onServerTap(state.servers[index]),
                  neos: neos,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MARK: - Particles

  Widget _buildParticles(NeosTheme neos) {
    return AnimatedBuilder(
      animation: _particleController,
      builder: (_, __) => CustomPaint(
        size: Size.infinite,
        painter: ParticlePainter(_particleController.value),
      ),
    );
  }

  void _showFilterSheet(NeosTheme neos) {
    showModalBottomSheet(
      context: context,
      backgroundColor: neos.graphite900,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(neos.radius2Xl),
        ),
      ),
      builder: (_) => _NeosFilterSheet(neos: neos),
    );
  }

  Color _getLoadColor(double loadPercent, NeosTheme neos) {
    if (loadPercent < 40) return neos.iceBlue;
    if (loadPercent < 70) return neos.warningAmber;
    return neos.signalRed;
  }
}

class _NeosServerListCard extends StatelessWidget {
  final VPNServer server;
  final bool isSelected;
  final bool isCurrent;
  final VoidCallback onTap;
  final NeosTheme neos;

  const _NeosServerListCard({
    required this.server,
    required this.isSelected,
    required this.isCurrent,
    required this.onTap,
    required this.neos,
  });

  Color _getLoadColor(double loadPercent) {
    if (loadPercent < 40) return neos.iceBlue;
    if (loadPercent < 70) return neos.warningAmber;
    return neos.signalRed;
  }

  @override
  Widget build(BuildContext context) {
    final loadPercent = server.loadPercent;
    final loadColor = _getLoadColor(loadPercent);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 160,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(neos.radiusXl),
          border: Border.all(
            color: isSelected || isCurrent
                ? loadColor.withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.06),
            width: isSelected || isCurrent ? 2 : 1,
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              neos.graphite900.withValues(alpha: 0.95),
              neos.graphite800.withValues(alpha: 0.95),
            ],
          ),
          boxShadow: isSelected || isCurrent
              ? [
                  BoxShadow(
                    color: loadColor.withValues(alpha: 0.2),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Флаг
            Text(server.flagEmoji, style: const TextStyle(fontSize: 28)),
            const SizedBox(height: 8),

            // Название
            Text(
              server.name,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: neos.coldSilver,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            Text(
              server.city ?? server.countryName,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: neos.coldSilverMuted,
                fontSize: 9,
              ),
            ),

            const SizedBox(height: 10),

            // Индикатор загрузки
            Container(
              width: 60,
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: Colors.white.withValues(alpha: 0.1),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: loadPercent / 100,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    gradient: LinearGradient(
                      colors: [loadColor, loadColor.withValues(alpha: 0.7)],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 6),

            Text(
              tr(
                '${loadPercent.toInt()}% загрузки',
                '${loadPercent.toInt()}% load',
              ),
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                color: loadColor,
                fontSize: 8,
                fontWeight: FontWeight.w600,
              ),
            ),

            if (isCurrent) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(neos.radiusSm),
                  color: neos.iceBlue.withValues(alpha: 0.15),
                  border: Border.all(
                    color: neos.iceBlue.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  tr('АКТИВЕН', 'ACTIVE'),
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    color: neos.iceBlue,
                    fontSize: 7,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NeosFilterSheet extends StatelessWidget {
  final NeosTheme neos;

  const _NeosFilterSheet({required this.neos});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                tr('ФИЛЬТРЫ', 'FILTERS'),
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  color: neos.iceBlue,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              NeosIconButton(
                icon: Icons.close_rounded,
                onPressed: () => Navigator.pop(context),
                size: 22,
                color: neos.coldSilverMuted,
                backgroundColor: neos.graphite800,
                borderRadius: 12,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _NeosFilterOption(
            icon: Icons.speed_rounded,
            label: tr(
              'Только быстрые (< 50% загрузки)',
              'Fast only (< 50% load)',
            ),
            neos: neos,
          ),
          _NeosFilterOption(
            icon: Icons.public_rounded,
            label: tr('По регионам', 'Region'),
            neos: neos,
          ),
          _NeosFilterOption(
            icon: Icons.favorite_rounded,
            label: tr('Избранные', 'Favorites'),
            neos: neos,
          ),
          _NeosFilterOption(
            icon: Icons.settings_ethernet_rounded,
            label: tr('Только WireGuard', 'WireGuard only'),
            neos: neos,
          ),
        ],
      ),
    );
  }
}

class _NeosFilterOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final NeosTheme neos;

  const _NeosFilterOption({
    required this.icon,
    required this.label,
    required this.neos,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: neos.iceBlue),
      title: Text(
        label,
        style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.coldSilver),
      ),
      trailing: NeosIconButton(
        icon: Icons.chevron_right_rounded,
        onPressed: () {},
        size: 20,
        color: neos.coldSilverMuted,
        backgroundColor: neos.graphite800,
        borderRadius: 12,
      ),
      onTap: () {},
    );
  }
}

// MARK: - Globe Painter

class _GlobePainter extends CustomPainter {
  final Animation<double> globeRotation;
  final Animation<double> pulseAnimation;
  final List<VPNServer> servers;
  final VPNServer? currentServer;
  final VPNServer? selectedServer;
  final Function(VPNServer) onServerTap;
  final NeosTheme theme;

  _GlobePainter({
    required this.globeRotation,
    required this.pulseAnimation,
    required this.servers,
    required this.currentServer,
    required this.selectedServer,
    required this.onServerTap,
    required this.theme,
  }) : super(repaint: Listenable.merge([globeRotation, pulseAnimation]));

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 20;

    // Атмосфера/свечение
    _drawAtmosphere(canvas, center, radius);

    // Сфера Земли
    _drawGlobeSphere(canvas, center, radius);

    // Сетка
    _drawGlobeGrid(canvas, center, radius);

    // Серверы
    _drawGlobeServers(canvas, center, radius);
  }

  void _drawAtmosphere(Canvas canvas, Offset center, double radius) {
    for (int i = 0; i < 5; i++) {
      final r = radius + 10 + i * 8;
      final opacity =
          0.03 *
          (1 - i / 5) *
          (0.5 + 0.5 * math.sin(pulseAnimation.value * 2 * math.pi));
      final paint = Paint()
        ..color = theme.iceBlue.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, r, paint);
    }
  }

  void _drawGlobeSphere(Canvas canvas, Offset center, double radius) {
    // Основной шар
    final spherePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(-0.3, -0.3),
        radius: 1.2,
        colors: [
          const Color(0xFF001122),
          const Color(0xFF000818),
          const Color(0xFF000008),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, spherePaint);

    // Континенты (маска)
    _drawContinentsMask(canvas, center, radius);
  }

  void _drawContinentsMask(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..color = theme.iceBlue.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;

    // Упрощённые контуры
    final continents = [
      // Северная Америка
      Rect.fromCenter(
        center: Offset(center.dx - radius * 0.6, center.dy - radius * 0.3),
        width: radius * 0.55,
        height: radius * 0.45,
      ),
      // Южная Америка
      Rect.fromCenter(
        center: Offset(center.dx - radius * 0.45, center.dy + radius * 0.25),
        width: radius * 0.3,
        height: radius * 0.55,
      ),
      // Европа/Африка
      Rect.fromCenter(
        center: Offset(center.dx + radius * 0.15, center.dy - radius * 0.1),
        width: radius * 0.5,
        height: radius * 0.6,
      ),
      // Азия
      Rect.fromCenter(
        center: Offset(center.dx + radius * 0.65, center.dy - radius * 0.2),
        width: radius * 0.75,
        height: radius * 0.55,
      ),
      // Австралия
      Rect.fromCenter(
        center: Offset(center.dx + radius * 0.6, center.dy + radius * 0.45),
        width: radius * 0.3,
        height: radius * 0.25,
      ),
    ];

    for (final rect in continents) {
      canvas.drawOval(rect, paint);
    }
  }

  void _drawGlobeGrid(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..color = theme.iceBlue.withValues(alpha: 0.12)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    // Мердианы (вращаются)
    final rotation = globeRotation.value * 2 * math.pi;
    for (int i = 0; i < 12; i++) {
      final angle = i * math.pi / 6 + rotation;
      final path = Path();
      for (double t = -math.pi / 2; t <= math.pi / 2; t += 0.05) {
        final x = center.dx + radius * math.cos(angle) * math.cos(t);
        final y = center.dy + radius * math.sin(t);
        if (t == -math.pi / 2) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }

    // Параллели
    for (int i = 1; i < 5; i++) {
      final r = radius * i / 5;
      canvas.drawCircle(center, r, paint);
    }

    // Экватор
    final equatorPaint = Paint()
      ..color = theme.iceBlue.withValues(alpha: 0.25)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius * 0.5, equatorPaint);
  }

  void _drawGlobeServers(Canvas canvas, Offset center, double radius) {
    for (final server in servers) {
      // 3D проекция на сферу
      final latRad = server.latitude * math.pi / 180;
      final lonRad =
          (server.longitude + globeRotation.value * 360) * math.pi / 180;

      final x = center.dx + radius * math.cos(latRad) * math.sin(lonRad);
      final y = center.dy - radius * math.sin(latRad) * 0.9;

      // Проверяем видимость (только передняя половина)
      final visible = math.cos(latRad) * math.sin(lonRad) > -0.1;
      if (!visible) continue;

      final isCurrent = currentServer?.id == server.id;
      final isSelected = selectedServer?.id == server.id;
      final loadPercent = server.loadPercent;

      Color serverColor;
      if (loadPercent < 40) {
        serverColor = theme.iceBlue;
      } else if (loadPercent < 70) {
        serverColor = theme.warningAmber;
      } else {
        serverColor = theme.signalRed;
      }

      final pulseScale = (isCurrent || isSelected)
          ? 1.0 + 0.4 * math.sin(pulseAnimation.value * 2 * math.pi)
          : 1.0;
      final baseSize = isCurrent ? 14.0 : (isSelected ? 12.0 : 9.0);

      // Пульсирующее свечение
      if ((isCurrent || isSelected) && visible) {
        final glowPaint = Paint()
          ..color = serverColor.withValues(alpha: 0.4 * pulseAnimation.value)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(x, y), baseSize * 2.5 * pulseScale, glowPaint);
      }

      // Внешнее кольцо
      final ringPaint = Paint()
        ..color = serverColor.withValues(
          alpha: isCurrent || isSelected ? 0.6 : 0.3,
        )
        ..strokeWidth = isCurrent ? 2.5 : 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(Offset(x, y), baseSize * pulseScale, ringPaint);

      // Точка
      final dotPaint = Paint()
        ..color = serverColor
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(x, y), baseSize * 0.5 * pulseScale, dotPaint);

      // Флаг для текущего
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
          Offset(x - textPainter.width / 2, y - baseSize * 2.5),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// MARK: - HUD Brackets Painter

class _HUDBracketsPainter extends CustomPainter {
  final NeosTheme theme;

  _HUDBracketsPainter(this.theme);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = theme.iceBlue.withValues(alpha: 0.18)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final bracketSize = 35.0;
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

    // Вертикальные линии по бокам
    final sidePaint = Paint()
      ..color = theme.iceBlue.withValues(alpha: 0.06)
      ..strokeWidth = 0.5;

    for (int i = 0; i < 10; i++) {
      final y = 60 + i * (size.height - 120) / 9;
      canvas.drawLine(Offset(20, y), Offset(28, y), sidePaint);
      canvas.drawLine(
        Offset(size.width - 20, y),
        Offset(size.width - 28, y),
        sidePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
