import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';

import '../../data/vpn_service.dart';
import 'wireguard_qr_scanner_screen.dart';

class ProtocolSettings extends StatefulWidget {
  const ProtocolSettings({super.key});
  @override
  State<ProtocolSettings> createState() => _ProtocolSettingsState();
}

class _ProtocolSettingsState extends State<ProtocolSettings> {
  String mode = 'loading';
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final value = await VPNService.protocolMode();
      if (mounted) {
        setState(() => mode = value);
      }
    } catch (_) {
      if (mounted) {
        setState(() => mode = 'error');
      }
    }
  }

  Future<void> change(String value, {bool scan = false}) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (value == 'remove') {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(tr('Отвязать AmneziaWG?', 'Unlink AmneziaWG?')),
            content: Text(
              tr(
                'Для повторной привязки понадобится QR-код. Профиль WireGuard сохранится.',
                'You will need the QR to link it again. WireGuard will be kept.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('Отмена', 'Cancel')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('Отвязать', 'Unlink')),
              ),
            ],
          ),
        );
        if (ok != true) {
          return;
        }
      }
      String? code;
      if (scan) {
        if (!mounted) {
          return;
        }
        code = await Navigator.push<String>(
          context,
          MaterialPageRoute(
            builder: (_) => const WireGuardQrScannerScreen(awg: true),
          ),
        );
        if (code == null) {
          return;
        }
      }
      await VPNService.setProtocol(value, qr: code);
      await refresh();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = tr(
            'Не удалось сохранить. Нужен мобильный QR AmneziaWG 3.1 от того же сервера НЕОСЬ.',
            'Cannot save. Use the NEOS mobile AmneziaWG 3.1 QR for the same server.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final paired = ['auto', 'wg', 'awg'].contains(mode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('Протокол VPN', 'VPN protocol'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (mode == 'loading')
          const LinearProgressIndicator()
        else if (mode == 'standalone')
          Text(
            tr(
              'AmneziaWG · отдельный профиль. Для смены откройте «Профили».',
              'AmneziaWG only. Open Profiles to switch.',
            ),
          )
        else if (mode == 'missing')
          Text(
            tr(
              'Сначала добавьте профиль WireGuard.',
              'Add a WireGuard profile first.',
            ),
          )
        else if (mode == 'error')
          TextButton(onPressed: refresh, child: Text(tr('Повторить', 'Retry')))
        else ...[
          if (paired) ...[
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'auto', label: Text(tr('Авто', 'Auto'))),
                const ButtonSegment(value: 'wg', label: Text('WG')),
                const ButtonSegment(value: 'awg', label: Text('AWG')),
              ],
              selected: {mode},
              onSelectionChanged: busy ? null : (s) => change(s.first),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                'Авто начинает с WireGuard и при потере связи пробует AmneziaWG. Изменения применятся при следующем подключении.',
                'Auto starts with WireGuard and tries AmneziaWG if the connection fails. Changes apply on reconnect.',
              ),
            ),
          ] else
            Text(
              tr(
                'Добавьте второй QR-код для автоматического переключения между WireGuard и AmneziaWG.',
                'Add a second QR code for automatic WireGuard and AmneziaWG switching.',
              ),
            ),
          TextButton.icon(
            onPressed: busy ? null : () => change('auto', scan: true),
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(
              paired
                  ? tr('Заменить QR AmneziaWG', 'Replace AmneziaWG QR')
                  : tr('Добавить QR AmneziaWG', 'Add AmneziaWG QR'),
            ),
          ),
          if (paired)
            TextButton(
              onPressed: busy ? null : () => change('remove'),
              child: Text(tr('Отвязать AmneziaWG', 'Unlink AmneziaWG')),
            ),
        ],
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const Divider(height: 28),
      ],
    );
  }
}
