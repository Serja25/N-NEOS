part of 'settings_bloc.dart';

abstract class SettingsEvent extends Equatable {
  const SettingsEvent();

  @override
  List<Object?> get props => [];
}

class SettingsLoad extends SettingsEvent {
  const SettingsLoad();
}

class SettingsUpdateAutoConnect extends SettingsEvent {
  final bool value;

  const SettingsUpdateAutoConnect(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateKillSwitch extends SettingsEvent {
  final bool value;

  const SettingsUpdateKillSwitch(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateWireGuard extends SettingsEvent {
  final bool value;

  const SettingsUpdateWireGuard(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateDNSProtection extends SettingsEvent {
  final bool value;

  const SettingsUpdateDNSProtection(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateTheme extends SettingsEvent {
  final ThemeMode value;

  const SettingsUpdateTheme(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateLocale extends SettingsEvent {
  final Locale value;

  const SettingsUpdateLocale(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateAnimations extends SettingsEvent {
  final bool value;

  const SettingsUpdateAnimations(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateBatterySaver extends SettingsEvent {
  final bool value;

  const SettingsUpdateBatterySaver(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdatePush extends SettingsEvent {
  final bool value;

  const SettingsUpdatePush(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateConnectionNotifications extends SettingsEvent {
  final bool value;

  const SettingsUpdateConnectionNotifications(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateSecurityNotifications extends SettingsEvent {
  final bool value;

  const SettingsUpdateSecurityNotifications(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsUpdateDynamicIsland extends SettingsEvent {
  final bool value;

  const SettingsUpdateDynamicIsland(this.value);

  @override
  List<Object> get props => [value];
}

class SettingsReset extends SettingsEvent {
  const SettingsReset();
}