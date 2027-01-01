import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../domain/entities/profile.dart';
import '../bloc/profile_bloc.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isLoaded) {
      _isLoaded = true;
      context.read<ProfileBloc>().add(const ProfileLoad());
    }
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
          'ПРОФИЛЬ',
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
            Tab(text: 'ПРОФИЛЬ'),
            Tab(text: 'БЕЗОПАСНОСТЬ'),
            Tab(text: 'УСТРОЙСТВА'),
          ],
        ),
      ),
      body: BlocConsumer<ProfileBloc, ProfileState>(
        listener: (context, state) {
          if (state.updateStatus == UpdateStatus.success) {
            _showSnackBar('Профиль обновлен', neos.successGreen);
          } else if (state.error != null &&
              state.updateStatus == UpdateStatus.failure) {
            _showSnackBar(state.error!, neos.signalRed);
          }

          if (state.passwordStatus == PasswordStatus.success) {
            _showSnackBar('Пароль изменен', neos.successGreen);
          } else if (state.error != null &&
              state.passwordStatus == PasswordStatus.failure) {
            _showSnackBar(state.error!, neos.signalRed);
          }

          if (state.devicesStatus == DevicesStatus.success) {
            _showSnackBar('Устройство удалено', neos.successGreen);
          }
        },
        builder: (context, state) {
          return TabBarView(
            controller: _tabController,
            children: [
              _buildProfileTab(state, neos),
              _buildSecurityTab(state, neos),
              _buildDevicesTab(state, neos),
            ],
          );
        },
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Color.alphaBlend(
          color.withValues(alpha: .21),
          const Color(0xef202430),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildProfileTab(ProfileState state, NeosTheme neos) {
    if (state.status == ProfileStatus.loading) {
      return Center(
        child: CircularProgressIndicator(
          color: neos.electricPurple,
          strokeWidth: 3,
        ),
      );
    }

    final profile = state.profile;

    if (profile == null) {
      return _buildErrorState('Профиль не загружен', neos);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _buildProfileHeader(profile, neos),
          const SizedBox(height: 24),
          _buildProfileForm(profile, state, neos),
          const SizedBox(height: 24),
          _buildVerificationStatus(profile, neos),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(UserProfile profile, NeosTheme neos) {
    return Container(
      padding: const EdgeInsets.all(24),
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
          color: neos.electricPurple.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: neos.glowPurple,
      ),
      child: Column(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: neos.graphite700,
                backgroundImage: profile.avatarUrl != null
                    ? NetworkImage(profile.avatarUrl!)
                    : null,
                child: profile.avatarUrl == null
                    ? Text(
                        profile.name.isNotEmpty
                            ? profile.name[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: neos.electricPurple,
                        ),
                      )
                    : null,
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    gradient: neos.gradientPurple,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.edit_rounded,
                    size: 16,
                    color: neos.voidBlack,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            profile.name,
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: neos.coldSilver,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            profile.email,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 13,
              color: neos.coldSilverDim,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              gradient: neos.gradientVoid,
              borderRadius: BorderRadius.circular(neos.radiusFull),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Text(
              'ID: ${profile.id.substring(0, 8).toUpperCase()}...',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: neos.coldSilverMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileForm(
    UserProfile profile,
    ProfileState state,
    NeosTheme neos,
  ) {
    final nameController = TextEditingController(text: profile.name);
    final phoneController = TextEditingController(text: profile.phone ?? '');

    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ЛИЧНЫЕ ДАННЫЕ',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: neos.coldSilver,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 16),
          NeosTextField(
            controller: nameController,
            label: 'ИМЯ',
            hint: 'Введите имя',
            prefixIcon: const Icon(Icons.person_outline_rounded),
          ),
          const SizedBox(height: 16),
          NeosTextField(
            controller: phoneController,
            label: 'ТЕЛЕФОН',
            hint: '+7 (XXX) XXX-XX-XX',
            keyboardType: TextInputType.phone,
            prefixIcon: const Icon(Icons.phone_outlined),
          ),
          const SizedBox(height: 20),
          NeosPrimaryButton(
            text: state.updateStatus == UpdateStatus.loading
                ? 'СОХРАНЕНИЕ...'
                : 'СОХРАНИТЬ ИЗМЕНЕНИЯ',
            isLoading: state.updateStatus == UpdateStatus.loading,
            onPressed: () {
              context.read<ProfileBloc>().add(
                ProfileUpdate(
                  name: nameController.text.trim(),
                  phone: phoneController.text.trim().isEmpty
                      ? null
                      : phoneController.text.trim(),
                ),
              );
            },
            height: 52,
            borderRadius: 16,
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationStatus(UserProfile profile, NeosTheme neos) {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'СТАТУС ВЕРИФИКАЦИИ',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: neos.coldSilver,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 16),
          _buildVerificationItem(
            'EMAIL',
            profile.emailVerified,
            Icons.mail_outline_rounded,
            profile.emailVerified ? 'Подтвержден' : 'Не подтвержден',
            neos,
          ),
          const SizedBox(height: 12),
          _buildVerificationItem(
            'ТЕЛЕФОН',
            profile.phoneVerified,
            Icons.phone_outlined,
            profile.phoneVerified ? 'Подтвержден' : 'Не подтвержден',
            neos,
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationItem(
    String label,
    bool verified,
    IconData icon,
    String status,
    NeosTheme neos,
  ) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: verified
                ? neos.successGreen.withValues(alpha: 0.15)
                : neos.warningAmber.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(neos.radiusLg),
          ),
          child: Icon(
            icon,
            color: verified ? neos.successGreen : neos.warningAmber,
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: neos.coldSilver,
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 11,
                  color: verified ? neos.successGreen : neos.warningAmber,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: verified ? neos.successGreen : neos.warningAmber,
            shape: BoxShape.circle,
          ),
          child: Icon(
            verified ? Icons.check_rounded : Icons.warning_amber_rounded,
            size: 12,
            color: neos.voidBlack,
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityTab(ProfileState state, NeosTheme neos) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _buildSecurityCard(
            'СМЕНА ПАРОЛЯ',
            'Обновите пароль для усиления безопасности',
            Icons.lock_outline_rounded,
            neos,
            onTap: () => _showChangePasswordDialog(neos),
          ),
          const SizedBox(height: 16),
          _buildSecurityCard(
            'ДВУХФАКТОРНАЯ АУТЕНТИФИКАЦИЯ',
            'Добавьте дополнительный слой защиты',
            Icons.security_rounded,
            neos,
            onTap: () {
              // TODO: Navigate to 2FA setup
            },
          ),
          const SizedBox(height: 16),
          _buildSecurityCard(
            'УПРАВЛЕНИЕ СЕССИЯМИ',
            'Просмотр и отзыв активных сессий',
            Icons.devices_rounded,
            neos,
            onTap: () {
              _tabController.animateTo(2); // Switch to devices tab
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityCard(
    String title,
    String subtitle,
    IconData icon,
    NeosTheme neos, {
    required VoidCallback onTap,
  }) {
    return Container(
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(neos.radiusXl),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: neos.gradientPurple,
                    borderRadius: BorderRadius.circular(neos.radiusLg),
                  ),
                  child: Icon(icon, color: neos.voidBlack, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: neos.coldSilver,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 13,
                          color: neos.coldSilverMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                NeosIconButton(
                  icon: Icons.chevron_right_rounded,
                  color: neos.coldSilverMuted,
                  onPressed: onTap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showChangePasswordDialog(NeosTheme neos) {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(neos.radius2Xl),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
          ),
          title: Text(
            'СМЕНА ПАРОЛЯ',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: neos.coldSilver,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NeosTextField(
                controller: currentController,
                label: 'ТЕКУЩИЙ ПАРОЛЬ',
                hint: 'Введите текущий пароль',
                obscureText: obscureCurrent,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscureCurrent
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: neos.coldSilverMuted,
                  ),
                  onPressed: () =>
                      setState(() => obscureCurrent = !obscureCurrent),
                ),
              ),
              const SizedBox(height: 16),
              NeosTextField(
                controller: newController,
                label: 'НОВЫЙ ПАРОЛЬ',
                hint: 'Минимум 8 символов',
                obscureText: obscureNew,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscureNew
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: neos.coldSilverMuted,
                  ),
                  onPressed: () => setState(() => obscureNew = !obscureNew),
                ),
              ),
              const SizedBox(height: 16),
              NeosTextField(
                controller: confirmController,
                label: 'ПОДТВЕРДИТЕ НОВЫЙ',
                hint: 'Повторите новый пароль',
                obscureText: obscureConfirm,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscureConfirm
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: neos.coldSilverMuted,
                  ),
                  onPressed: () =>
                      setState(() => obscureConfirm = !obscureConfirm),
                ),
              ),
            ],
          ),
          actions: [
            NeosTextButton(
              text: 'ОТМЕНА',
              onPressed: () => Navigator.pop(context),
            ),
            NeosPrimaryButton(
              text: 'ИЗМЕНИТЬ',
              isFullWidth: false,
              onPressed: () {
                if (newController.text == confirmController.text &&
                    newController.text.length >= 8) {
                  Navigator.pop(context);
                  context.read<ProfileBloc>().add(
                    ProfileChangePassword(
                      currentPassword: currentController.text,
                      newPassword: newController.text,
                    ),
                  );
                }
              },
              borderRadius: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDevicesTab(ProfileState state, NeosTheme neos) {
    if (state.devicesStatus == DevicesStatus.loading) {
      return Center(
        child: CircularProgressIndicator(
          color: neos.electricPurple,
          strokeWidth: 3,
        ),
      );
    }

    if (state.devices.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.devices_rounded, size: 56, color: neos.coldSilverMuted),
            const SizedBox(height: 16),
            Text(
              'НЕТ ПРИВЯЗАННЫХ УСТРОЙСТВ',
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: neos.coldSilverMuted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Устройства добавляются автоматически при входе',
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 14,
                color: neos.coldSilverMuted.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: state.devices.length,
      itemBuilder: (context, index) {
        final device = state.devices[index];
        return _buildDeviceTile(device, state, neos);
      },
    );
  }

  Widget _buildDeviceTile(Device device, ProfileState state, NeosTheme neos) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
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
          color: device.isActive
              ? neos.successGreen.withValues(alpha: 0.3)
              : Colors.white.withValues(alpha: 0.06),
          width: device.isActive ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: device.isActive ? neos.gradientBlue : neos.gradientVoid,
              borderRadius: BorderRadius.circular(neos.radiusLg),
            ),
            child: Icon(
              _getDeviceIcon(device.platform),
              color: device.isActive ? neos.voidBlack : neos.coldSilverMuted,
              size: 24,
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
                        device.name,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: neos.coldSilver,
                        ),
                      ),
                    ),
                    if (device.isCurrentDevice)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          gradient: neos.gradientPurple,
                          borderRadius: BorderRadius.circular(neos.radiusFull),
                        ),
                        child: Text(
                          'ТЕКУЩЕЕ',
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            color: neos.voidBlack,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    if (device.isActive && !device.isCurrentDevice) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: neos.successGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${device.platform} • ${device.model}',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                    color: neos.coldSilverDim,
                  ),
                ),
                Text(
                  'Последний вход: ${_formatDate(device.lastConnectedAt ?? device.createdAt)}',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 10,
                    color: neos.coldSilverMuted,
                  ),
                ),
              ],
            ),
          ),
          if (!device.isCurrentDevice)
            NeosIconButton(
              icon: Icons.delete_outline_rounded,
              color: neos.signalRed,
              backgroundColor: neos.signalRed.withValues(alpha: 0.1),
              onPressed: () => _showRevokeDeviceDialog(device, neos),
            ),
        ],
      ),
    );
  }

  void _showRevokeDeviceDialog(Device device, NeosTheme neos) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(neos.radius2Xl),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        title: Text(
          'ОТВЯЗАТЬ УСТРОЙСТВО?',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: neos.coldSilver,
          ),
        ),
        content: Text(
          'Устройство "${device.name}" будет удалено из доверенных. При следующем входе потребуется повторная авторизация.',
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
            text: 'ОТВЯЗАТЬ',
            isFullWidth: false,
            onPressed: () {
              Navigator.pop(context);
              context.read<ProfileBloc>().add(
                ProfileRevokeDevice(deviceId: device.id),
              );
            },
          ),
        ],
      ),
    );
  }

  IconData _getDeviceIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'ios':
        return Icons.phone_iphone_rounded;
      case 'android':
        return Icons.phone_android_rounded;
      case 'macos':
        return Icons.laptop_mac_rounded;
      case 'windows':
        return Icons.desktop_windows_rounded;
      case 'linux':
        return Icons.computer_rounded;
      default:
        return Icons.devices_rounded;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  Widget _buildErrorState(String message, NeosTheme neos) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline_rounded, size: 56, color: neos.signalRed),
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
          ),
          const SizedBox(height: 24),
          NeosPrimaryButton(
            text: 'ПОВТОРИТЬ',
            isFullWidth: false,
            onPressed: () =>
                context.read<ProfileBloc>().add(const ProfileLoad()),
            borderRadius: 16,
          ),
        ],
      ),
    );
  }
}
