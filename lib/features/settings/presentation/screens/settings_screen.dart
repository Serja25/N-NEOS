import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../bloc/settings_bloc.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final neos = NeosTheme();

    return Scaffold(
      backgroundColor: neos.voidBlack,
      appBar: AppBar(
        title: Text(
          'НАСТРОЙКИ',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
      ),
      body: BlocConsumer<SettingsBloc, SettingsState>(
        listener: (context, state) {
          if (state.error != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.error!),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _buildVPNSection(context, state, neos),
              const SizedBox(height: 24),
              _buildAppearanceSection(context, state, neos),
              const SizedBox(height: 24),
              _buildNotificationsSection(context, state, neos),
              const SizedBox(height: 24),
              _buildDataPrivacySection(context, state, neos),
              const SizedBox(height: 24),
              _buildAboutSection(context, neos),
              const SizedBox(height: 32),
              _buildLogoutButton(context, neos),
            ],
          );
        },
      ),
    );
  }

  Widget _buildVPNSection(
    BuildContext context,
    SettingsState state,
    NeosTheme neos,
  ) {
    return _buildSection('VPN', [
      _buildSwitchTile(
        'АВТОПОДКЛЮЧЕНИЕ',
        'Автоматически подключаться при запуске',
        Icons.auto_fix_high_rounded,
        state.autoConnect,
        (value) =>
            context.read<SettingsBloc>().add(SettingsUpdateAutoConnect(value)),
        neos,
      ),
      _buildSwitchTile(
        'KILL SWITCH',
        'Блокировать интернет при разрыве VPN',
        Icons.shield_rounded,
        state.killSwitch,
        (value) =>
            context.read<SettingsBloc>().add(SettingsUpdateKillSwitch(value)),
        neos,
        isCritical: true,
      ),
      _buildSwitchTile(
        'ПРОТОКОЛ WIREGUARD',
        'Использовать современный протокол',
        Icons.bolt_rounded,
        state.useWireGuard,
        (value) =>
            context.read<SettingsBloc>().add(SettingsUpdateWireGuard(value)),
        neos,
      ),
      _buildSwitchTile(
        'DNS ЗАЩИТА',
        'Защита от утечек DNS',
        Icons.dns_rounded,
        state.dnsProtection,
        (value) => context.read<SettingsBloc>().add(
          SettingsUpdateDNSProtection(value),
        ),
        neos,
      ),
    ], neos);
  }

  Widget _buildAppearanceSection(
    BuildContext context,
    SettingsState state,
    NeosTheme neos,
  ) {
    return _buildSection('ВНЕШНИЙ ВИД', [
      _buildSelectTile<ThemeMode>(
        context,
        'ТЕМА',
        _getThemeModeLabel(state.themeMode),
        Icons.palette_outlined,
        ThemeMode.values,
        (mode) => _getThemeModeLabel(mode),
        state.themeMode,
        (value) => context.read<SettingsBloc>().add(SettingsUpdateTheme(value)),
        neos,
      ),
      _buildSelectTile<Locale>(
        context,
        'ЯЗЫК',
        _getLocaleLabel(state.locale),
        Icons.language_rounded,
        [const Locale('ru'), const Locale('en')],
        (loc) => _getLocaleLabel(loc),
        state.locale,
        (value) =>
            context.read<SettingsBloc>().add(SettingsUpdateLocale(value)),
        neos,
      ),
      _buildSwitchTile(
        'АНИМАЦИИ',
        'Включить анимации интерфейса',
        Icons.animation_rounded,
        state.animationsEnabled,
        (value) =>
            context.read<SettingsBloc>().add(SettingsUpdateAnimations(value)),
        neos,
      ),
      _buildSwitchTile(
        'РЕЖИМ ЭКОНОМИИ БАТАРЕИ',
        'Уменьшить потребление энергии',
        Icons.battery_saver_rounded,
        state.batterySaver,
        (value) =>
            context.read<SettingsBloc>().add(SettingsUpdateBatterySaver(value)),
        neos,
      ),
    ], neos);
  }

  Widget _buildNotificationsSection(
    BuildContext context,
    SettingsState state,
    NeosTheme neos,
  ) {
    return _buildSection('УВЕДОМЛЕНИЯ', [
      _buildSwitchTile(
        'PUSH УВЕДОМЛЕНИЯ',
        'Получать уведомления о статусе VPN',
        Icons.notifications_rounded,
        state.pushEnabled,
        (value) => context.read<SettingsBloc>().add(SettingsUpdatePush(value)),
        neos,
      ),
      _buildSwitchTile(
        'СТАТУС ПОДКЛЮЧЕНИЯ',
        'Уведомлять при подключении/отключении',
        Icons.wifi_rounded,
        state.connectionNotifications,
        (value) => context.read<SettingsBloc>().add(
          SettingsUpdateConnectionNotifications(value),
        ),
        neos,
      ),
      _buildSwitchTile(
        'ПРЕДУПРЕЖДЕНИЯ',
        'Уведомления о безопасности',
        Icons.warning_amber_rounded,
        state.securityNotifications,
        (value) => context.read<SettingsBloc>().add(
          SettingsUpdateSecurityNotifications(value),
        ),
        neos,
      ),
      _buildSwitchTile(
        'DYNAMIC ISLAND / LIVE ACTIVITIES',
        'Показывать комету VPN в Dynamic Island (iOS)',
        Icons.phone_iphone_rounded,
        state.dynamicIslandEnabled,
        (value) => context.read<SettingsBloc>().add(
          SettingsUpdateDynamicIsland(value),
        ),
        neos,
      ),
    ], neos);
  }

  Widget _buildDataPrivacySection(
    BuildContext context,
    SettingsState state,
    NeosTheme neos,
  ) {
    return _buildSection('ДАННЫЕ И ПРИВАТНОСТЬ', [
      _buildActionTile(
        'ЭКСПОРТ ДАННЫХ',
        'Скачать все ваши данные',
        Icons.download_rounded,
        neos,
        onTap: () => _showExportDialog(context, neos),
      ),
      _buildActionTile(
        'УДАЛИТЬ АККАУНТ',
        'Безвозвратно удалить аккаунт',
        Icons.delete_forever_rounded,
        neos,
        isDestructive: true,
        onTap: () => _showDeleteAccountDialog(context, neos),
      ),
      _buildActionTile(
        'ОЧИСТИТЬ КЭШ',
        'Освободить место на устройстве',
        Icons.cleaning_services_rounded,
        neos,
        onTap: () => _showClearCacheDialog(context, neos),
      ),
      _buildActionTile(
        'СБРОСИТЬ НАСТРОЙКИ',
        'Вернуть настройки по умолчанию',
        Icons.restore_rounded,
        neos,
        onTap: () => _showResetSettingsDialog(context, neos),
      ),
    ], neos);
  }

  Widget _buildAboutSection(BuildContext context, NeosTheme neos) {
    return _buildSection('О ПРИЛОЖЕНИИ', [
      _buildActionTile(
        'ВЕРСИЯ ПРИЛОЖЕНИЯ',
        '1.0.0 (build 1)',
        Icons.info_outline_rounded,
        neos,
        showTrailing: false,
      ),
      _buildActionTile(
        'УСЛОВИЯ ИСПОЛЬЗОВАНИЯ',
        'Политика конфиденциальности и условия',
        Icons.article_rounded,
        neos,
        onTap: () => _launchUrl('https://neos.io/terms'),
      ),
      _buildActionTile(
        'ПОЛИТИКА КОНФИДЕНЦИАЛЬНОСТИ',
        'Как мы защищаем ваши данные',
        Icons.privacy_tip_rounded,
        neos,
        onTap: () => _launchUrl('https://neos.io/privacy'),
      ),
      _buildActionTile(
        'ОТКРЫТЫЙ КОД',
        'Библиотеки и лицензии',
        Icons.code_rounded,
        neos,
        onTap: () => _showLicensesDialog(context, neos),
      ),
      _buildActionTile(
        'ПОДДЕРЖКА',
        'Связаться с командой НЕОСЬ',
        Icons.support_agent_rounded,
        neos,
        onTap: () => _launchUrl('https://neos.io/support'),
      ),
    ], neos);
  }

  Widget _buildSection(String title, List<Widget> children, NeosTheme neos) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: neos.electricPurple,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                neos.graphite900.withValues(alpha: 0.8),
                neos.graphite800.withValues(alpha: 0.8),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(neos.radiusXl),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSwitchTile(
    String title,
    String subtitle,
    IconData icon,
    bool value,
    ValueChanged<bool> onChanged,
    NeosTheme neos, {
    bool isCritical = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.04),
            width: 1,
          ),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: isCritical ? neos.gradientBlue : neos.gradientVoid,
                  borderRadius: BorderRadius.circular(neos.radiusLg),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.04),
                  ),
                ),
                child: Icon(
                  icon,
                  color: isCritical ? neos.iceBlue : neos.coldSilverDim,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: neos.coldSilver,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 11,
                        color: neos.coldSilverMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: isCritical
                    ? neos.iceBlue
                    : neos.electricPurple,
                activeTrackColor:
                    (isCritical ? neos.iceBlue : neos.electricPurple)
                        .withValues(alpha: 0.5),
                inactiveThumbColor: neos.coldSilverMuted,
                inactiveTrackColor: neos.graphite700,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectTile<T>(
    BuildContext context,
    String title,
    String currentValue,
    IconData icon,
    List<T> options,
    String Function(T) getLabel,
    T currentSelection,
    ValueChanged<T> onChanged,
    NeosTheme neos,
  ) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.04),
            width: 1,
          ),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showSelectDialog(
            context,
            title,
            options,
            getLabel,
            currentSelection,
            onChanged,
            neos,
          ),
          borderRadius: BorderRadius.circular(neos.radiusXl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: neos.gradientVoid,
                    borderRadius: BorderRadius.circular(neos.radiusLg),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.04),
                    ),
                  ),
                  child: Icon(icon, color: neos.coldSilverDim, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: neos.coldSilver,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currentValue,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 11,
                          color: neos.coldSilverMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                NeosIconButton(
                  icon: Icons.chevron_right_rounded,
                  color: neos.coldSilverMuted,
                  onPressed: () => _showSelectDialog(
                    context,
                    title,
                    options,
                    getLabel,
                    currentSelection,
                    onChanged,
                    neos,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionTile(
    String title,
    String subtitle,
    IconData icon,
    NeosTheme neos, {
    bool showTrailing = true,
    bool isDestructive = false,
    VoidCallback? onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.04),
            width: 1,
          ),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(neos.radiusXl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: isDestructive
                        ? LinearGradient(
                            colors: [
                              neos.signalRed.withValues(alpha: 0.2),
                              neos.signalRedDim.withValues(alpha: 0.2),
                            ],
                          )
                        : neos.gradientVoid,
                    borderRadius: BorderRadius.circular(neos.radiusLg),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.04),
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: isDestructive ? neos.signalRed : neos.coldSilverDim,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isDestructive
                              ? neos.signalRed
                              : neos.coldSilver,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 11,
                          color: neos.coldSilverMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showTrailing)
                  NeosIconButton(
                    icon: isDestructive
                        ? Icons.delete_forever_rounded
                        : Icons.chevron_right_rounded,
                    color: isDestructive
                        ? neos.signalRed
                        : neos.coldSilverMuted,
                    onPressed: onTap,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSelectDialog<T>(
    BuildContext context,
    String title,
    List<T> options,
    String Function(T) getLabel,
    T currentSelection,
    ValueChanged<T> onChanged,
    NeosTheme neos,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(neos.radius2Xl),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: neos.coldSilver,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: options.map((option) {
            final isSelected = option == currentSelection;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  onChanged(option);
                  Navigator.pop(context);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? neos.electricPurple.withValues(alpha: 0.15)
                        : Colors.transparent,
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withValues(alpha: 0.04),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          getLabel(option),
                          style: TextStyle(
                            fontFamily: 'SpaceGrotesk',
                            fontSize: 15,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: isSelected
                                ? neos.electricPurple
                                : neos.coldSilver,
                          ),
                        ),
                      ),
                      if (isSelected)
                        Icon(
                          Icons.check_rounded,
                          color: neos.electricPurple,
                          size: 20,
                        ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showExportDialog(BuildContext context, NeosTheme neos) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(neos.radius2Xl),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        title: Text(
          'ЭКСПОРТ ДАННЫХ',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: neos.coldSilver,
          ),
        ),
        content: Text(
          'Подготовить файл со всеми вашими данными для скачивания?',
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 14,
            color: neos.coldSilverDim,
          ),
        ),
        actions: [
          NeosTextButton(
            text: 'ОТМЕНА',
            onPressed: () => Navigator.pop(context),
          ),
          NeosPrimaryButton(
            text: 'ЭКСПОРТИРОВАТЬ',
            isFullWidth: false,
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Данные подготовлены для экспорта'),
                  backgroundColor: Color.alphaBlend(
                    neos.successGreen.withValues(alpha: .21),
                    const Color(0xef202430),
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            borderRadius: 16,
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context, NeosTheme neos) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(neos.radius2Xl),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        title: Text(
          'УДАЛЕНИЕ АККАУНТА',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: neos.signalRed,
          ),
        ),
        content: Text(
          'Это действие необратимо. Все ваши данные, подписка и история будут удалены навсегда. Вы уверены?',
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 14,
            color: neos.coldSilverDim,
          ),
        ),
        actions: [
          NeosTextButton(
            text: 'ОТМЕНА',
            onPressed: () => Navigator.pop(context),
          ),
          NeosDangerButton(
            text: 'УДАЛИТЬ НАВСЕГДА',
            isFullWidth: false,
            onPressed: () {
              Navigator.pop(context);
              // TODO: Implement account deletion
            },
          ),
        ],
      ),
    );
  }

  void _showClearCacheDialog(BuildContext context, NeosTheme neos) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(neos.radius2Xl),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        title: Text(
          'ОЧИСТКА КЭША',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: neos.coldSilver,
          ),
        ),
        content: Text(
          'Освободить место на устройстве, удалив временные файлы?',
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 14,
            color: neos.coldSilverDim,
          ),
        ),
        actions: [
          NeosTextButton(
            text: 'ОТМЕНА',
            onPressed: () => Navigator.pop(context),
          ),
          NeosSecondaryButton(
            text: 'ОЧИСТИТЬ',
            isFullWidth: false,
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Кэш очищен'),
                  backgroundColor: Color.alphaBlend(
                    neos.successGreen.withValues(alpha: .21),
                    const Color(0xef202430),
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showResetSettingsDialog(BuildContext context, NeosTheme neos) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(neos.radius2Xl),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        title: Text(
          'СБРОС НАСТРОЕК',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: neos.warningAmber,
          ),
        ),
        content: Text(
          'Вернуть все настройки к значениям по умолчанию?',
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 14,
            color: neos.coldSilverDim,
          ),
        ),
        actions: [
          NeosTextButton(
            text: 'ОТМЕНА',
            onPressed: () => Navigator.pop(context),
          ),
          NeosSecondaryButton(
            text: 'СБРОСИТЬ',
            isFullWidth: false,
            onPressed: () {
              Navigator.pop(context);
              context.read<SettingsBloc>().add(const SettingsReset());
            },
          ),
        ],
      ),
    );
  }

  void _showLicensesDialog(BuildContext context, NeosTheme neos) {
    showLicensePage(
      context: context,
      applicationName: 'НЕОСЬ',
      applicationVersion: '1.0.0',
      applicationIcon: Icon(
        Icons.shield_rounded,
        color: neos.electricPurple,
        size: 40,
      ),
      applicationLegalese: '© 2024 НЕОСЬ. Secret Technology Organization.',
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildLogoutButton(BuildContext context, NeosTheme neos) {
    return NeosDangerButton(
      text: 'ВЫЙТИ ИЗ АККАУНТА',
      onPressed: () => _showLogoutDialog(context, neos),
    );
  }

  void _showLogoutDialog(BuildContext context, NeosTheme neos) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(neos.radius2Xl),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        title: Text(
          'ВЫХОД ИЗ АККАУНТА',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: neos.coldSilver,
          ),
        ),
        content: Text(
          'Вы уверены, что хотите выйти?',
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 14,
            color: neos.coldSilverDim,
          ),
        ),
        actions: [
          NeosTextButton(
            text: 'ОТМЕНА',
            onPressed: () => Navigator.pop(context),
          ),
          NeosDangerButton(
            text: 'ВЫЙТИ',
            isFullWidth: false,
            onPressed: () {
              Navigator.pop(context);
              context.go('/login');
            },
          ),
        ],
      ),
    );
  }

  String _getThemeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return 'Тёмная (по умолчанию)';
      case ThemeMode.light:
        return 'Светлая';
      case ThemeMode.system:
        return 'Системная';
    }
  }

  String _getLocaleLabel(Locale locale) {
    switch (locale.languageCode) {
      case 'ru':
        return 'Русский';
      case 'en':
        return 'English';
      default:
        return locale.languageCode;
    }
  }
}
