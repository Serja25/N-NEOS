import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';

import '../../data/phone_profiles.dart';
import '../../data/vpn_service.dart';

class RevokeProfile {
  final Map<String, dynamic> profile;
  const RevokeProfile(this.profile);
}

class ServerFlag extends StatelessWidget {
  final String? code;
  const ServerFlag(this.code, {super.key});
  @override
  Widget build(BuildContext context) {
    final country = code?.trim().toUpperCase() ?? '';
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(country)) {
      return const Icon(Icons.public, size: 23, color: Color(0xff99ddff));
    }
    return Text(
      String.fromCharCodes(country.codeUnits.map((v) => v + 127397)),
      semanticsLabel: country,
      style: const TextStyle(fontSize: 24, height: 1.2),
    );
  }
}

class ServerPicker extends StatelessWidget {
  final PhoneProfiles inbox;
  const ServerPicker(this.inbox, {super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
    child: FractionallySizedBox(
      heightFactor: .75,
      child: ListenableBuilder(
        listenable: inbox,
        builder: (context, _) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 6, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Выбор сервера', 'Select server'),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Обновить', 'Refresh'),
                    onPressed: inbox.busy ? null : () => inbox.sync(),
                    icon: const Icon(Icons.refresh),
                  ),
                  IconButton(
                    tooltip: tr('Закрыть', 'Close'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            if (inbox.busy) const LinearProgressIndicator(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ServerRows(inbox),
                  if (inbox.message != null)
                    Text(
                      inbox.message!,
                      style: const TextStyle(color: Color(0xff99ddff)),
                    ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(context, ProfileAction.manage),
              icon: const Icon(Icons.tune),
              label: Text(tr('Профили VPN', 'VPN profiles')),
            ),
          ],
        ),
      ),
    ),
  );
}

enum ProfileAction { manage }

class ServerRows extends StatefulWidget {
  final PhoneProfiles inbox;
  const ServerRows(this.inbox, {super.key});
  @override
  State<ServerRows> createState() => _ServerRowsState();
}

class _ServerRowsState extends State<ServerRows> {
  late final _local = Future.wait([
    VPNService.selectedProfile(),
    VPNService.savedQr(),
  ]);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<String?>>(
    future: _local,
    builder: (context, snapshot) {
      final inbox = widget.inbox;
      final selected = snapshot.data?.first;
      final qr = snapshot.data?.last;
      final rows = <Widget>[];
      for (final p in inbox.profiles) {
        String? raw;
        try {
          raw = inbox.configuration(p);
        } catch (_) {
          /* Show an unavailable profile without crashing the menu. */
        }
        final active = raw != null && VPNService.matchesProfile(selected, raw);
        final location = PhoneProfiles.profileLocation(p);
        final protocol = p['awg'] == null ? 'WG' : 'AWG';
        final name = [
          location?.country,
          p['name'],
        ].whereType<String>().where((s) => s.isNotEmpty).toSet().join(' · ');
        rows.add(
          ListTile(
            key: ValueKey('server-${p['id']}'),
            contentPadding: EdgeInsets.zero,
            leading: ServerFlag(location?.code),
            selected: active,
            selectedColor: const Color(0xff86e5ff),
            title: Text(
              name.isEmpty ? p['server'].toString() : name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '$protocol · ${p['endpoint']}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active)
                  Icon(
                    Icons.check_circle,
                    semanticLabel: tr('Выбран', 'Selected'),
                    color: const Color(0xff86e5ff),
                    size: 19,
                  ),
                IconButton(
                  tooltip: tr('Удалить профиль', 'Delete profile'),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Color(0xffff8993),
                  ),
                  onPressed: inbox.busy || raw == null
                      ? null
                      : () => Navigator.pop(context, RevokeProfile(p)),
                ),
              ],
            ),
            onTap: raw == null ? null : () => Navigator.pop(context, raw),
          ),
        );
      }
      if (qr != null && qr.isNotEmpty) {
        final active = VPNService.matchesProfile(selected, qr);
        rows.add(
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: ServerFlag(VPNService.profileCountry(qr)),
            title: Text(tr('Сохранённый QR-профиль', 'Saved QR profile')),
            subtitle: Text(
              VPNService.profileLabel(qr) ??
                  tr('Адрес недоступен', 'Address unavailable'),
            ),
            trailing: active
                ? const Icon(Icons.check_circle, color: Color(0xff86e5ff))
                : null,
            onTap: () => Navigator.pop(context, qr),
          ),
        );
      }
      if (rows.isEmpty &&
          !inbox.busy &&
          snapshot.connectionState == ConnectionState.done) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            tr(
              'Нет сохранённых серверов. Добавьте профиль в настройках.',
              'No saved servers. Add a profile in Settings.',
            ),
          ),
        );
      }
      return Column(children: rows);
    },
  );
}
