import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../domain/entities/server.dart';
import '../bloc/servers_bloc.dart';

class ServersScreen extends StatefulWidget {
  const ServersScreen({super.key});

  @override
  State<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends State<ServersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    context.read<ServersBloc>().add(const ServersLoad());
    context.read<ServersBloc>().add(const ServersLoadGroups());
    context.read<ServersBloc>().add(const ServersLoadBest());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return Scaffold(
      backgroundColor: neos.voidBlack,
      appBar: AppBar(
        title: Text(
          'СЕРВЕРЫ',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'ВСЕ СЕРВЕРЫ'),
            Tab(text: 'ПО СТРАНАМ'),
          ],
        ),
      ),
      body: BlocConsumer<ServersBloc, ServersState>(
        listener: (context, state) {
          if (state.error != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.error!,
                  style: TextStyle(fontFamily: 'SpaceGrotesk', color: neos.coldSilver),
                ),
                backgroundColor: neos.graphite800,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(neos.radiusLg),
                  side: BorderSide(color: neos.signalRed.withValues(alpha: 0.3)),
                ),
              ),
            );
          }
        },
        builder: (context, state) {
          return Column(
            children: [
              _buildSearchBar(state, neos),
              _buildBestServerCard(state, neos),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildAllServersList(state, neos),
                    _buildCountryGroups(state, neos),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSearchBar(ServersState state, NeosTheme neos) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: NeosSearchField(
        hint: 'ПОИСК СЕРВЕРОВ...',
        onChanged: (query) {
          context.read<ServersBloc>().add(ServersSearch(query: query));
        },
      ),
    );
  }

  Widget _buildBestServerCard(ServersState state, NeosTheme neos) {
    if (state.bestServerStatus != BestServerStatus.success || state.bestServer == null) {
      return const SizedBox.shrink();
    }

    final server = state.bestServer!;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: neos.gradientPurple,
        borderRadius: BorderRadius.circular(neos.radiusXl),
        boxShadow: neos.glowPurple,
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: neos.voidBlack.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(neos.radiusLg),
            ),
            child: Icon(
              Icons.flash_on_rounded,
              color: neos.voidBlack,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'РЕКОМЕНДУЕМЫЙ СЕРВЕР',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: neos.voidBlack.withValues(alpha: 0.7),
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  server.name,
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: neos.voidBlack,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${server.country}, ${server.city}  •  ${server.ping}ms  •  ${server.loadPercentage.toStringAsFixed(0)}% нагрузка',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                    color: neos.voidBlack.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          NeosIconButton(
            icon: Icons.arrow_forward_ios_rounded,
            color: neos.voidBlack,
            backgroundColor: neos.voidBlack.withValues(alpha: 0.15),
            onPressed: () {
              // TODO: Connect to this server
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAllServersList(ServersState state, NeosTheme neos) {
    if (state.status == ServersStatus.loading) {
      return Center(
        child: CircularProgressIndicator(
          color: neos.electricPurple,
          strokeWidth: 3,
        ),
      );
    }

    if (state.status == ServersStatus.failure) {
      return _buildErrorState(state.error ?? 'Ошибка загрузки серверов', neos);
    }

    if (state.filteredServers.isEmpty) {
      return _buildEmptyState(neos);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: state.filteredServers.length,
      itemBuilder: (context, index) {
        final server = state.filteredServers[index];
        return _buildServerTile(server, state, neos);
      },
    );
  }

  Widget _buildCountryGroups(ServersState state, NeosTheme neos) {
    if (state.groupsStatus == GroupsStatus.loading) {
      return Center(
        child: CircularProgressIndicator(
          color: neos.electricPurple,
          strokeWidth: 3,
        ),
      );
    }

    if (state.groupsStatus == GroupsStatus.failure) {
      return _buildErrorState(state.error ?? 'Ошибка загрузки групп серверов', neos);
    }

    if (state.serverGroups.isEmpty) {
      return _buildEmptyState(neos);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: state.serverGroups.length,
      itemBuilder: (context, index) {
        final group = state.serverGroups[index];
        return _buildCountryGroup(group, state, neos);
      },
    );
  }

  Widget _buildCountryGroup(ServerGroup group, ServersState state, NeosTheme neos) {
    final isSelected = state.selectedCountryCode == group.countryCode;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            neos.graphite900.withValues(alpha: 0.9),
            neos.graphite800.withValues(alpha: 0.9),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(neos.radiusXl),
        border: Border.all(
          color: isSelected ? neos.iceBlue.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.06),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
        ),
        child: ExpansionTile(
          initiallyExpanded: isSelected,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: isSelected ? neos.gradientBlue : neos.gradientPurple,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                group.countryCode.toUpperCase(),
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: isSelected ? neos.voidBlack : neos.voidBlack,
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          title: Text(
            group.country,
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: neos.coldSilver,
            ),
          ),
          subtitle: Text(
            '${group.servers.length} серверов',
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 11,
              color: neos.coldSilverMuted,
            ),
          ),
          trailing: isSelected
              ? Icon(Icons.check_circle_rounded, color: neos.iceBlue, size: 24)
              : Icon(Icons.expand_more_rounded, color: neos.coldSilverMuted, size: 24),
          onExpansionChanged: (expanded) {
            context.read<ServersBloc>().add(ServersFilterCountry(
                  countryCode: expanded ? group.countryCode : null,
                ));
          },
          children: group.servers.map((server) => _buildServerTile(server, state, neos, compact: true)).toList(),
        ),
      ),
    );
  }

  Widget _buildServerTile(Server server, ServersState state, NeosTheme neos, {bool compact = false}) {
    final isFavorite = server.isFavorite;

    return Container(
      margin: EdgeInsets.only(bottom: compact ? 8 : 12),
      padding: compact ? const EdgeInsets.all(14) : const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            neos.graphite900.withValues(alpha: 0.8),
            neos.graphite800.withValues(alpha: 0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(compact ? neos.radiusLg : neos.radiusXl),
        border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 40 : 48,
            height: compact ? 40 : 48,
            decoration: BoxDecoration(
              color: _getStatusColor(server.status, neos).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _getStatusIcon(server.status),
              color: _getStatusColor(server.status, neos),
              size: compact ? 18 : 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        server.name,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: compact ? 14 : 16,
                          fontWeight: FontWeight.w600,
                          color: neos.coldSilver,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!compact) ...[
                      _buildPingBadge(server.ping, neos),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
                if (!compact) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${server.country}, ${server.city}',
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 12,
                          color: neos.coldSilverDim,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        '${server.ping} ms',
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 11,
                          color: _getPingColor(server.ping, neos),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 16),
                      _buildLoadIndicator(server.loadPercentage, neos),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 4),
                  Text(
                    '${server.country}, ${server.city}  •  ${server.ping}ms  •  ${server.loadPercentage.toStringAsFixed(0)}% нагрузка',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      color: neos.coldSilverMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NeosIconButton(
                icon: isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: isFavorite ? neos.warningAmber : neos.coldSilverMuted,
                size: 20,
                onPressed: () {
                  context.read<ServersBloc>().add(ServersToggleFavorite(serverId: server.id));
                },
              ),
              if (!compact)
                NeosIconButton(
                  icon: Icons.arrow_forward_ios_rounded,
                  color: neos.coldSilverMuted,
                  size: 16,
                  onPressed: () {
                    // TODO: Show server details or connect
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPingBadge(int ping, NeosTheme neos) {
    Color color = _getPingColor(ping, neos);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(neos.radiusFull),
      ),
      child: Text(
        '${ping}ms',
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildLoadIndicator(double percentage, NeosTheme neos) {
    Color color;
    if (percentage < 0.5) {
      color = neos.successGreen;
    } else if (percentage < 0.8) {
      color = neos.warningAmber;
    } else {
      color = neos.signalRed;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 5,
          decoration: BoxDecoration(
            color: neos.graphite700,
            borderRadius: BorderRadius.circular(2.5),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: percentage.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2.5),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${(percentage * 100).toStringAsFixed(0)}%',
          style: TextStyle(
            fontFamily: 'JetBrainsMono',
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState(String message, NeosTheme neos) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 56,
              color: neos.signalRed,
            ),
            const SizedBox(height: 20),
            Text(
              'ОШИБКА',
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: neos.coldSilver,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 14,
                color: neos.coldSilverMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            NeosPrimaryButton(
              text: 'ПОВТОРИТЬ',
              isFullWidth: false,
              onPressed: () => context.read<ServersBloc>().add(const ServersLoad()),
              borderRadius: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(NeosTheme neos) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.dns_outlined,
            size: 56,
            color: neos.coldSilverMuted,
          ),
          const SizedBox(height: 20),
          Text(
            'СЕРВЕРЫ НЕ НАЙДЕНЫ',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: neos.coldSilverMuted,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(ServerStatus status, NeosTheme neos) {
    switch (status) {
      case ServerStatus.online:
        return neos.successGreen;
      case ServerStatus.offline:
        return neos.signalRed;
      case ServerStatus.maintenance:
        return neos.warningAmber;
    }
  }

  Color _getPingColor(int ping, NeosTheme neos) {
    if (ping < 50) return neos.successGreen;
    if (ping < 100) return neos.warningAmber;
    return neos.signalRed;
  }

  IconData _getStatusIcon(ServerStatus status) {
    switch (status) {
      case ServerStatus.online:
        return Icons.wifi_rounded;
      case ServerStatus.offline:
        return Icons.wifi_off_rounded;
      case ServerStatus.maintenance:
        return Icons.build_rounded;
    }
  }
}