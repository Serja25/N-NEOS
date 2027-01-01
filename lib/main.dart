import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';

import 'app.dart';
import 'injection_container.dart' as di;

Future<void> _startMessaging() async {
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint('Firebase unavailable: ${error.runtimeType}');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Messaging is optional. Do not hold the first frame for a platform call.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(_startMessaging()),
  );
  await Future.wait([_initDependencies(), _readAppearance()]);
  runApp(const App());
}

Future<void> _readAppearance() async {
  try {
    await loadAppearance();
  } catch (error) {
    debugPrint('Appearance unavailable: ${error.runtimeType}');
  }
}

Future<void> _initDependencies() async {
  try {
    await di.initDependencies();
  } catch (error) {
    debugPrint('Dependencies unavailable: ${error.runtimeType}');
  }
}
