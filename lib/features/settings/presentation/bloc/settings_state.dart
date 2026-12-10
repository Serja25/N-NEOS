part of 'settings_bloc.dart';

enum SettingsStatus {
  initial,
  loading,
  loaded,
  failure,
}

class SettingsState extends Equatable {
  // VPN settings
  final bool autoConnect;
  final bool killSwitch;
  final bool useWireGuard;
  final bool dnsProtection;

  // Appearance settings
  final ThemeMode themeMode;
  final Locale locale;
  final bool animationsEnabled;
  final bool batterySaver;

  // Notifications settings
  final bool pushEnabled;
  final bool connectionNotifications;
  final bool securityNotifications;
  final bool dynamicIslandEnabled;

  // Status
  final SettingsStatus status;
  final String? error;

  const SettingsState({
    // VPN defaults
    this.autoConnect = false,
    this.killSwitch = true,
    this.useWireGuard = true,
    this.dnsProtection = true,
    // Appearance defaults
    this.themeMode = ThemeMode.dark,
    this.locale = const Locale('ru'),
    this.animationsEnabled = true,
    this.batterySaver = false,
    // Notifications defaults
    this.pushEnabled = true,
    this.connectionNotifications = true,
    this.securityNotifications = true,
    this.dynamicIslandEnabled = true,
    // Status
    this.status = SettingsStatus.initial,
    this.error,
  });

  const SettingsState.initial()
      : autoConnect = false,
        killSwitch = true,
        useWireGuard = true,
        dnsProtection = true,
        themeMode = ThemeMode.dark,
        locale = const Locale('ru'),
        animationsEnabled = true,
        batterySaver = false,
        pushEnabled = true,
        connectionNotifications = true,
        securityNotifications = true,
        dynamicIslandEnabled = true,
        status = SettingsStatus.initial,
        error = null;

  SettingsState copyWith({
    bool? autoConnect,
    bool? killSwitch,
    bool? useWireGuard,
    bool? dnsProtection,
    ThemeMode? themeMode,
    Locale? locale,
    bool? animationsEnabled,
    bool? batterySaver,
    bool? pushEnabled,
    bool? connectionNotifications,
    bool? securityNotifications,
    bool? dynamicIslandEnabled,
    SettingsStatus? status,
    String? error,
  }) {
    return SettingsState(
      autoConnect: autoConnect ?? this.autoConnect,
      killSwitch: killSwitch ?? this.killSwitch,
      useWireGuard: useWireGuard ?? this.useWireGuard,
      dnsProtection: dnsProtection ?? this.dnsProtection,
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      animationsEnabled: animationsEnabled ?? this.animationsEnabled,
      batterySaver: batterySaver ?? this.batterySaver,
      pushEnabled: pushEnabled ?? this.pushEnabled,
      connectionNotifications: connectionNotifications ?? this.connectionNotifications,
      securityNotifications: securityNotifications ?? this.securityNotifications,
      dynamicIslandEnabled: dynamicIslandEnabled ?? this.dynamicIslandEnabled,
      status: status ?? this.status,
      error: error ?? this.error,
    );
  }

  @override
  List<Object?> get props => [
        autoConnect,
        killSwitch,
        useWireGuard,
        dnsProtection,
        themeMode,
        locale,
        animationsEnabled,
        batterySaver,
        pushEnabled,
        connectionNotifications,
        securityNotifications,
        dynamicIslandEnabled,
        status,
        error,
      ];
}