import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The native preference drives the iOS Live Activity across app launches.
class LiveActivityPreference {
  static const _channel = MethodChannel('neos/live_activity');

  static bool get ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<bool?> read() => _invoke('getEnabled');

  static Future<bool?> write(bool enabled) => _invoke('setEnabled', enabled);

  static Future<bool?> beginManualDisconnect() =>
      _invoke('beginManualDisconnect');

  static Future<bool?> finishManualDisconnect(bool stopped) =>
      _invoke('finishManualDisconnect', stopped);

  static Future<bool?> _invoke(String method, [bool? value]) async {
    if (!ios) return null;
    try {
      return await _channel.invokeMethod<bool>(method, value);
    } on MissingPluginException {
      return null; // ActivityKit 16.2+ is unavailable.
    } on PlatformException {
      return null;
    }
  }
}
