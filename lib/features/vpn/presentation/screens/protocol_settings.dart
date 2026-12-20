import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';

import '../../data/vpn_service.dart';

class ProtocolSettings extends StatefulWidget {
  const ProtocolSettings({super.key});
  @override
  State<ProtocolSettings> createState() => _ProtocolSettingsState();
}

class _ProtocolSettingsState extends State<ProtocolSettings> {
  String mode = 'loading';
  String? error;
  bool busy = false;
  String selectedMode = 'awg';
  String? wgId;
  Map<String, String> labels = {};
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final value = await VPNService.protocolMode();
      if (value == 'standalone') {
        final options = await VPNService.standaloneOptions();
        selectedMode = options.mode;
        wgId = options.selected;
        labels = options.labels;
      }
      if (mounted) {
        setState(() => mode = value);
      }
    } catch (_) {
      if (mounted) {
        setState(() => mode = 'error');
      }
    }
  }

  Future<void> change(String value) async {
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
            title: Text(tr('Отвязать AWG?', 'Unlink AWG?')),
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
      if (mode == 'standalone') {
        await VPNService.setStandaloneMode(value, wgId);
      } else {
        await VPNService.setProtocol(value);
      }
      await refresh();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = mode == 'standalone'
              ? tr(
                  'Обновите профили и повторите выбор.',
                  'Refresh profiles and try again.',
                )
              : tr(
                  'Не удалось сохранить. Нужен мобильный QR AWG 3.1 от того же сервера НЕОСЬ.',
                  'Cannot save. Use the NEOS mobile AWG 3.1 QR for the same server.',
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
        else if (mode == 'standalone') ...[
          if (labels.length > 1)
            DropdownButton<String>(
              value: wgId,
              hint: Text(tr('Выберите профиль WG', 'Choose a WG profile')),
              isExpanded: true,
              items: [
                for (final option in labels.entries)
                  DropdownMenuItem(
                    value: option.key,
                    child: Text(option.value),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (id) {
                      setState(() => wgId = id);
                      if (selectedMode != 'awg') change(selectedMode);
                    },
            ),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: 'auto',
                enabled: wgId != null,
                label: Text(tr('Авто', 'Auto')),
              ),
              ButtonSegment(
                value: 'wg',
                enabled: wgId != null,
                label: const Text('WG'),
              ),
              const ButtonSegment(value: 'awg', label: Text('AWG')),
            ],
            selected: {selectedMode},
            onSelectionChanged: busy ? null : (s) => change(s.first),
          ),
          const SizedBox(height: 8),
          Text(
            labels.isEmpty
                ? tr(
                    'Выбран AmneziaWG 3.1. Для WG и «Авто» получите профиль WireGuard этого сервера и обновите «Профили».',
                    'AmneziaWG 3.1 is selected. To enable WG and Auto, get a WireGuard profile for this server and refresh Profiles.',
                  )
                : tr(
                    'Изменения применятся при следующем подключении. «Авто» начинает с WG и при потере связи пробует AWG.',
                    'Changes apply on the next connection. Auto tries WG first and switches to AWG if needed.',
                  ),
          ),
        ] else if (mode == 'missing')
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
                'Авто начинает с WireGuard и при потере связи пробует AWG. Изменения применятся при следующем подключении.',
                'Auto starts with WireGuard and tries AWG if the connection fails. Changes apply on reconnect.',
              ),
            ),
          ] else
            Text(
              tr(
                'Добавьте AWG через «Сканировать QR-код» в настройках.',
                'Add AWG using Scan QR code in Settings.',
              ),
            ),
          if (paired)
            TextButton(
              onPressed: busy ? null : () => change('remove'),
              child: Text(tr('Отвязать AWG', 'Unlink AWG')),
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
