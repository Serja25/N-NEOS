import 'dart:ui' show ImageFilter;

import 'package:flutter_svg/flutter_svg.dart';

import '../../data/country_names.dart';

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
    if (!countryNames.containsKey(country)) {
      return const Icon(Icons.public, size: 23, color: Color(0xff99ddff));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SvgPicture.asset(
        'assets/flags/$country.svg',
        key: ValueKey('flag-$country'),
        semanticsLabel: countryNames[country]![english ? 1 : 0],
        width: 30,
        height: 20,
        fit: BoxFit.cover,
      ),
    );
  }
}

class RemoveLocal {
  final String profile;
  const RemoveLocal(this.profile);
}

class _CountryButton extends StatelessWidget {
  final String endpoint;
  final String? code;
  final PhoneProfiles inbox;
  const _CountryButton(this.endpoint, this.code, this.inbox);
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('Выбрать страну', 'Select country'),
    icon: ServerFlag(inbox.overrideFor(endpoint) ?? code),
    onPressed: endpoint.isEmpty
        ? null
        : () async {
            final lang = english ? 1 : 0;
            final codes = countryNames.keys.toList()
              ..sort(
                (a, b) =>
                    countryNames[a]![lang].compareTo(countryNames[b]![lang]),
              );
            var query = '';
            final result = await showDialog<String>(
              context: context,
              builder: (ctx) => StatefulBuilder(
                builder: (ctx, refresh) {
                  final matches = codes
                      .where(
                        (k) =>
                            k.toLowerCase().contains(query) ||
                            countryNames[k]!.any(
                              (s) => s.toLowerCase().contains(query),
                            ),
                      )
                      .toList();
                  return SimpleDialog(
                    title: Text(tr('Страна сервера', 'Server country')),
                    children: [
                      SizedBox(
                        width: 360,
                        height: MediaQuery.sizeOf(ctx).height * .48,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: TextField(
                                decoration: InputDecoration(
                                  hintText: tr(
                                    'Название или код',
                                    'Name or code',
                                  ),
                                  prefixIcon: const Icon(Icons.search),
                                ),
                                onChanged: (s) => refresh(
                                  () => query = s.trim().toLowerCase(),
                                ),
                              ),
                            ),
                            ListTile(
                              leading: ServerFlag(code),
                              title: Text(tr('Автоматически', 'Automatic')),
                              onTap: () => Navigator.pop(ctx, ''),
                            ),
                            Expanded(
                              child: ListView.builder(
                                itemCount: matches.length,
                                itemBuilder: (_, i) {
                                  final k = matches[i];
                                  return ListTile(
                                    key: ValueKey('country-$k'),
                                    leading: ServerFlag(k),
                                    title: Text(countryNames[k]![lang]),
                                    trailing: Text(k),
                                    onTap: () => Navigator.pop(ctx, k),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
            if (result == null || !context.mounted) return;
            try {
              await inbox.setCountry(endpoint, result);
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      tr(
                        'Не удалось сохранить страну',
                        'Could not save country',
                      ),
                    ),
                  ),
                );
              }
            }
          },
  );
}

typedef ProfileRemoval = Future<void> Function(Object, ValueChanged<String>);

class ServerPicker extends StatefulWidget {
  final PhoneProfiles inbox;
  final ProfileRemoval onRemove;
  const ServerPicker(this.inbox, {required this.onRemove, super.key});
  @override
  State<ServerPicker> createState() => _ServerPickerState();
}

class _ServerPickerState extends State<ServerPicker> {
  bool removing = false;
  int revision = 0;
  String? notice;
  Future<void> remove(Object request) async {
    if (removing) return;
    setState(() {
      removing = true;
      notice = null;
    });
    try {
      await widget.onRemove(request, (text) {
        if (mounted) setState(() => notice = text);
      });
    } finally {
      if (mounted) {
        setState(() {
          removing = false;
          revision++;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inbox = widget.inbox;
    const radius = BorderRadius.all(Radius.circular(32));
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: FractionallySizedBox(
        heightFactor: .76,
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: const Color(0x50ffffff), width: .8),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xa636455d), Color(0xb8111828)],
                ),
              ),
              child: Theme(
                data: Theme.of(context).copyWith(
                  iconButtonTheme: IconButtonThemeData(
                    style: IconButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0x14ffffff),
                    ),
                  ),
                  textButtonTheme: TextButtonThemeData(
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xff85caff),
                    ),
                  ),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListenableBuilder(
                    listenable: inbox,
                    builder: (context, _) => Column(
                      children: [
                        Container(
                          width: 38,
                          height: 5,
                          margin: const EdgeInsets.only(top: 9),
                          decoration: BoxDecoration(
                            color: Colors.white38,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 6, 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  tr('Выбор сервера', 'Select server'),
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: tr('Обновить', 'Refresh'),
                                onPressed: inbox.busy || removing
                                    ? null
                                    : () {
                                        setState(() => notice = null);
                                        inbox.sync();
                                      },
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
                        if (inbox.busy || removing)
                          const LinearProgressIndicator(minHeight: 2),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                              Text(
                                tr(
                                  'Нажмите на флаг или глобус, чтобы выбрать страну.',
                                  'Tap a flag or globe to select a country.',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Material(
                                  color: const Color(0x16ffffff),
                                  child: IgnorePointer(
                                    ignoring: removing,
                                    child: ServerRows(
                                      inbox,
                                      key: ValueKey(revision),
                                      onRemove: remove,
                                    ),
                                  ),
                                ),
                              ),

                              if (inbox.message != null)
                                Text(
                                  inbox.message!,
                                  style: const TextStyle(
                                    color: Color(0xff99ddff),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (notice != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                            child: Semantics(
                              liveRegion: true,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0x30ffffff),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Text(
                                  notice!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        TextButton.icon(
                          onPressed: removing
                              ? null
                              : () => Navigator.pop(
                                  context,
                                  ProfileAction.manage,
                                ),
                          icon: const Icon(Icons.tune),
                          label: Text(tr('Профили VPN', 'VPN profiles')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum ProfileAction { manage }

class ServerRows extends StatefulWidget {
  final PhoneProfiles inbox;
  final ValueChanged<Object>? onRemove;
  const ServerRows(this.inbox, {this.onRemove, super.key});
  @override
  State<ServerRows> createState() => _ServerRowsState();
}

class _ServerRowsState extends State<ServerRows> {
  void remove(Object request) {
    if (widget.onRemove != null) {
      widget.onRemove!(request);
    } else {
      Navigator.pop(context, request);
    }
  }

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
      final known = <String>[];
      for (final p in inbox.profiles) {
        String? raw;
        try {
          raw = inbox.configuration(p);
          known.add(raw);
        } catch (_) {
          /* Show an unavailable profile without crashing the menu. */
        }
        final active = raw != null && VPNService.matchesProfile(selected, raw);
        final location = PhoneProfiles.profileLocation(p);
        final protocol = p['awg'] == null ? 'WG' : 'AWG';
        final endpoint = p['endpoint']?.toString() ?? '';
        final manual = inbox.overrideFor(endpoint);
        final name = [
          manual == null
              ? location?.country
              : countryNames[manual]![english ? 1 : 0],
          p['name'],
        ].whereType<String>().where((s) => s.isNotEmpty).toSet().join(' · ');
        rows.add(
          ListTile(
            key: ValueKey('server-${p['id']}'),
            contentPadding: EdgeInsets.zero,
            leading: _CountryButton(endpoint, location?.code, inbox),
            selected: active,
            selectedColor: const Color(0xff86e5ff),
            title: Text(
              name.isEmpty ? p['server'].toString() : name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '$protocol · ${p['endpoint']}',
              style: const TextStyle(fontSize: 12, color: Colors.white70),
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
                  onPressed: inbox.busy ? null : () => remove(RevokeProfile(p)),
                ),
              ],
            ),
            onTap: raw == null ? null : () => Navigator.pop(context, raw),
          ),
        );
      }

      for (final local in [qr, selected]) {
        if (local == null ||
            local.isEmpty ||
            known.any((p) => VPNService.matchesProfile(local, p))) {
          continue;
        }
        known.add(local);
        final active = VPNService.matchesProfile(selected, local);
        rows.add(
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _CountryButton(
              VPNService.profileEndpoint(local),
              VPNService.profileCountry(local),
              inbox,
            ),
            title: Text(
              local == qr
                  ? tr('Сохранённый QR-профиль', 'Saved QR profile')
                  : tr('Локальный профиль', 'Local profile'),
            ),
            subtitle: Text(
              VPNService.profileLabel(local) ??
                  tr('Адрес недоступен', 'Address unavailable'),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active)
                  const Icon(Icons.check_circle, color: Color(0xff86e5ff)),
                IconButton(
                  tooltip: tr('Удалить с телефона', 'Remove from phone'),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Color(0xffff8993),
                  ),
                  onPressed: () => remove(RemoveLocal(local)),
                ),
              ],
            ),
            onTap: () => Navigator.pop(context, local),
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
      return Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: .5,
                indent: 58,
                color: Colors.white24,
              ),
            row,
          ],
        ],
      );
    },
  );
}
