import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Claims the splash once for this install before handing control to Flutter.
Future<bool> claimFirstLaunchSplash({Directory? supportDirectory}) async {
  try {
    final platform = defaultTargetPlatform;
    if (platform != TargetPlatform.android && platform != TargetPlatform.iOS) {
      return false;
    }
    final directory =
        supportDirectory ?? await getApplicationSupportDirectory();
    // The marker is installation data, not a setting. An in-app reset clears
    // credentials and preferences but must not replay the first-run intro.
    final marker = File.fromUri(
      directory.uri.resolve('neos-first-launch-handled'),
    );
    if (await marker.exists()) return false;
    final prefs = await SharedPreferences.getInstance();
    // Any settings from an older app install are affirmative upgrade evidence.
    if (prefs.getKeys().isNotEmpty) {
      await marker.create(recursive: true, exclusive: true);
      return false;
    }
    final info = await PackageInfo.fromPlatform();
    final installed = info.installTime;
    final updated = info.updateTime;
    if (installed == null || updated == null) return false;

    final fresh = switch (platform) {
      // Android supplies the actual first-install and last-replacement times.
      TargetPlatform.android => installed.isAtSameMomentAs(updated),
      // iOS supplies Documents creation time and the bundle modification time.
      // An older bundle may have been packed before install; a much newer
      // bundle with older data indicates that the install was updated.
      TargetPlatform.iOS => !updated.isAfter(
        installed.add(const Duration(seconds: 5)),
      ),
      _ => false,
    };
    await marker.create(recursive: true, exclusive: true);
    return fresh;
  } catch (_) {
    // An unavailable platform store must never block the actual app.
    return false;
  }
}
