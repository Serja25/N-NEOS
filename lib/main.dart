import 'package:neos/core/appearance.dart';
import 'package:neos/core/storage/first_launch_splash.dart';

import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'injection_container.dart' as di;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _log('FLUTTER_ERR: ${details.exception}\n${details.stack}');
  };

  try {
    _log('=== START ===');

    try {
      await Firebase.initializeApp();
      _log('Firebase OK');
    } catch (e, s) {
      _log('Firebase ERR: $e\n$s');
    }

    try {
      await di.initDependencies();
      _log('DI OK');
    } catch (e, s) {
      _log('DI ERR: $e\n$s');
    }

    _log('runApp...');
    try {
      await loadAppearance();
    } catch (_) {}
    final showFirstLaunchSplash = await claimFirstLaunchSplash();
    runApp(App(showFirstLaunchSplash: showFirstLaunchSplash));
    _log('runApp OK');
  } catch (e, s) {
    _log('FATAL: $e\n$s');
    rethrow;
  }
}

void _log(String msg) {
  final line = '${DateTime.now().toIso8601String()} $msg';
  debugPrint(line);
  try {
    final dir = Directory('/data/user/0/com.novavpn.app/cache');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/startup.log')
        .writeAsStringSync('$line\n', mode: FileMode.append);
  } catch (_) {}
}
