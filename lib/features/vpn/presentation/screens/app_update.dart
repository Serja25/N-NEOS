import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:neos/core/appearance.dart';

import '../../data/phone_profiles.dart';

bool validUpdate(Map<String, dynamic>? info, int current) {
  if (info == null ||
      info['build'] is! int ||
      info['size'] is! int ||
      info['version'] is! String ||
      info['sha256'] is! String) {
    return false;
  }
  final int size = info['size'];
  return info['build'] > current &&
      size > 0 &&
      size <= 250 * 1024 * 1024 &&
      RegExp(r'^[a-f0-9]{64}$').hasMatch(info['sha256']) &&
      RegExp(r'^\d+\.\d+\.\d+$').hasMatch(info['version']);
}

class AppUpdate extends StatefulWidget {
  const AppUpdate({super.key, required this.inbox});
  final PhoneProfiles inbox;
  @override
  State<AppUpdate> createState() => _AppUpdateState();
}

class _AppUpdateState extends State<AppUpdate> {
  static bool downloading = false;
  bool busy = false;
  String status = '';
  double? progress;
  Map<String, dynamic>? next;
  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> check() async {
    if (busy) return;
    setState(() {
      busy = true;
      next = null;
      status = tr('Проверяем обновления…', 'Checking for updates…');
    });
    try {
      final local = await PackageInfo.fromPlatform();
      await widget.inbox.sync();
      final info = widget.inbox.appUpdate;
      if (!widget.inbox.paired) {
        status = tr(
          'Привяжите телефон в разделе «Веб-панель».',
          'Link this device in Web panel.',
        );
      } else if (info == null) {
        status = tr(
          'Нет ответа от панели обновлений. Проверьте подключение.',
          'Update service unavailable. Check your connection.',
        );
      } else if (validUpdate(info, int.parse(local.buildNumber))) {
        next = info;
        status = tr(
          'Доступна НЕОСЬ ${info['version']} · ${info['build']}',
          'NEOS ${info['version']} · ${info['build']} available',
        );
      } else {
        status = tr(
          'Установлена версия ${local.version} · ${local.buildNumber}. Новых версий нет.',
          'Installed ${local.version} · ${local.buildNumber}. No updates available.',
        );
      }
    } catch (_) {
      status = tr('Ошибка проверки', 'Update check failed');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> install() async {
    final info = next;
    if (info == null || busy || downloading) return;
    downloading = true;
    setState(() {
      busy = true;
      progress = 0;
      status = tr('Загрузка…', 'Downloading…');
    });
    try {
      final file = await widget.inbox.downloadAppUpdate(
        info['build'],
        info['size'],
        (n, total) {
          if (mounted && total > 0 && (n / total - (progress ?? 0)) >= 0.005) {
            setState(() => progress = n / total);
          }
        },
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      setState(() {
        progress = null;
        status = Platform.isIOS
            ? tr('Проверяем IPA…', 'Checking IPA…')
            : tr('Проверяем подпись…', 'Checking signature…');
      });
      if (Platform.isIOS) {
        final shared = await const MethodChannel('neos/updates')
            .invokeMethod<bool>('shareIPA', {
              'path': file.path,
              'sha256': info['sha256'],
            });
        status = shared == true
            ? tr(
                'Завершите установку через DDE Store.',
                'Complete installation in DDE Store.',
              )
            : tr('Передача отменена.', 'Sharing cancelled.');
        return;
      }
      await const MethodChannel('neos/updates')
          .invokeMethod<bool>('install', info['sha256']);
      status = tr(
        'Подтвердите установку в Android.',
        'Confirm installation in Android.',
      );
    } catch (_) {
      status = tr(
        'Не удалось загрузить или проверить файл. Обновите список и попробуйте снова.',
        'Download or verification failed. Check again.',
      );
    } finally {
      downloading = false;
      if (mounted) {
        setState(() {
          busy = false;
          progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(status, style: const TextStyle(color: Colors.white, fontSize: 17)),
      const SizedBox(height: 16),
      if (busy) LinearProgressIndicator(value: progress),
      if (next != null && !busy)
        FilledButton(
          onPressed: install,
          child: Text(
            Platform.isIOS
                ? tr('Скачать IPA', 'Download IPA')
                : tr('Скачать и установить', 'Download and install'),
          ),
        ),
      TextButton(
        onPressed: busy ? null : check,
        child: Text(tr('Проверить обновления', 'Check for updates')),
      ),
      Text(
        Platform.isIOS
            ? tr(
                'Выберите DDE Store в меню «Поделиться» или сохраните IPA в «Файлы» и импортируйте в DDE Store. Потребуется подпись приложения и VPN-расширения.',
                'Choose DDE Store in the share sheet or save to Files and import the IPA in DDE Store. Both the app and VPN extension require signing.',
              )
            : tr(
                'Новые версии поступают из панели НЕОСЬ. Установка начнётся только после вашего подтверждения в Android.',
                'Updates come from the NEOS panel. Installation requires your confirmation in Android.',
              ),
        style: const TextStyle(color: Color(0xffa4a4ab)),
      ),
    ],
  );
}
