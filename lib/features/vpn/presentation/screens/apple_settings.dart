import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSwitch, CupertinoPageRoute;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:neos/core/theme/portal_themes.dart';
import 'package:neos/features/settings/data/live_activity_preference.dart';

import '../../data/phone_profiles.dart';
import 'phone_profiles_screen.dart';
import 'protocol_settings.dart';
import 'app_update.dart';

const _blue = Color(0xff409cff);
const _secondary = Color(0xffa4a4ab);
const _panel = Color(0xff1c1c1e);

class AppleSettings extends StatelessWidget {
  const AppleSettings({
    super.key,
    required this.inbox,
    required this.onProfiles,
    required this.onScan,
    this.startTiming,
  });
  final Future<String?>? startTiming;
  final PhoneProfiles inbox;
  final VoidCallback onProfiles;
  final VoidCallback onScan;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: appearance,
    builder: (context, revision, _) {
      void open(String title, Widget Function() content) {
        Navigator.of(context).push(
          CupertinoPageRoute<void>(
            builder: (context) => ValueListenableBuilder<int>(
              valueListenable: appearance,
              builder: (context, rev, child) =>
                  _Page(title: title, body: [content()]),
            ),
          ),
        );
      }

      Widget choice(
        int index,
        List<String> items,
        Future<void> Function(int) save,
      ) => _Group([
        for (final (i, label) in items.indexed)
          _Row(
            label: label,
            checked: i == index,
            onTap: () async {
              await save(i);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
      ]);
      final panel = tr('Веб-панель', 'Web panel');
      final colors = tr('Цвета интерфейса', 'Interface colors');
      final motion = tr('Портал', 'Portal');
      final background = tr('Фон', 'Background');
      final language = tr('Язык', 'Language');
      final game = tr('Выбор игры', 'Choose game');
      final protocol = tr('Способ подключения', 'Connection mode');
      return _Page(
        title: tr('Настройки', 'Settings'),
        root: true,
        body: [
          _Heading(tr('Учётная запись', 'Account')),
          ListenableBuilder(
            listenable: inbox,
            builder: (_, child) => _Group([
              _Row(
                label: panel,
                symbol: Icons.devices_rounded,
                color: 0xff008cdd,
                value: inbox.paired
                    ? tr('Привязано', 'Paired')
                    : tr('Привязать', 'Pair'),
                onTap: () => open(panel, () => _PanelLink(inbox: inbox)),
              ),
            ]),
          ),
          _Note(
            tr(
              'Привязка приложения по электронной почте.',
              'Link the app using your email address.',
            ),
          ),
          if (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
            _Group([
              _Row(
                label: tr('Обновление приложения', 'App update'),
                symbol: Icons.system_update_rounded,
                color: 0xff30b661,
                onTap: () => open(
                  tr('Обновление приложения', 'App update'),
                  () => AppUpdate(inbox: inbox),
                ),
              ),
            ]),
          _Heading(tr('Подключение', 'Connection')),
          _Group([
            _Row(
              label: tr('Профили VPN', 'VPN profiles'),
              symbol: Icons.vpn_key_rounded,
              color: 0xff0a84ff,
              onTap: onProfiles,
            ),
            _Row(
              label: tr('Сканировать QR-код', 'Scan QR code'),
              symbol: Icons.qr_code_scanner,
              color: 0xff30b661,
              onTap: onScan,
            ),
            if (defaultTargetPlatform == TargetPlatform.iOS ||
                defaultTargetPlatform == TargetPlatform.android)
              _Row(
                label: protocol,
                symbol: Icons.swap_vert_rounded,
                color: 0xff30b661,
                onTap: () => open(protocol, () => const ProtocolSettings()),
              ),
          ]),
          _Note(
            tr(
              'Выбор сервера и сканирование QR-кода.',
              'Choose a server or scan a QR code.',
            ),
          ),
          if (startTiming != null)
            FutureBuilder<String?>(
              future: startTiming,
              builder: (_, snapshot) => snapshot.data == null
                  ? const SizedBox.shrink()
                  : _Note(snapshot.data!),
            ),
          if (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android)
            const _DirectRU(),
          _Heading(tr('Внешний вид', 'Appearance')),
          _Group([
            _Row(
              label: colors,
              symbol: Icons.palette_rounded,
              color: 0xffaf52de,
              value: tr(palettes[palette].$1, palettes[palette].$2),
              onTap: () =>
                  open(colors, () => PortalThemes(key: ValueKey(palette))),
            ),
            _Row(
              label: motion,
              symbol: Icons.auto_awesome_rounded,
              color: 0xff5856d6,
              value: tr(motions[portalMotion].$1, motions[portalMotion].$2),
              onTap: () => open(
                motion,
                () => _Group([
                  for (final (i, label) in motions.indexed)
                    _Row(
                      label: tr(label.$1, label.$2),
                      checked: portalMotion == i,
                      onTap: () => changeAppearance(motion: i),
                    ),
                ]),
              ),
            ),
            _Row(
              label: background,
              symbol: Icons.landscape_rounded,
              color: 0xff009fba,
              value: tr(backdrops[skyMotion].$1, backdrops[skyMotion].$2),
              onTap: () => open(
                background,
                () => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Heading(tr('Анимация фона', 'Background animation')),
                    _Group([
                      for (final (i, label) in backdrops.indexed)
                        _Row(
                          label: tr(label.$1, label.$2),
                          checked: skyMotion == i,
                          onTap: () => changeAppearance(sky: i),
                        ),
                    ]),
                    _Heading(tr('Цвет фона', 'Background color')),
                    _Group([
                      for (final (i, label) in skyNames.indexed)
                        _Row(
                          label: tr(label.$1, label.$2),
                          swatch: skies[i],
                          checked: skyColor == i,
                          onTap: () => changeAppearance(bg: i),
                        ),
                    ]),
                  ],
                ),
              ),
            ),
          ]),
          if (LiveActivityPreference.ios) const _LiveActivitySwitch(),
          _Heading(tr('Приложение', 'App')),
          _Group([
            _Row(
              label: language,
              symbol: Icons.language_rounded,
              color: 0xff007aff,
              value: english ? 'English' : 'Русский',
              onTap: () => open(
                language,
                () => choice(english ? 1 : 0, [
                  'Русский',
                  'English',
                ], (i) => changeAppearance(en: i == 1)),
              ),
            ),
            _Row(
              label: tr('Игровой режим', 'Game mode'),
              symbol: Icons.sports_esports_rounded,
              color: 0xffff9500,
              toggle: gameMode,
              onTap: () => changeAppearance(game: !gameMode),
            ),
            if (gameMode)
              _Row(
                label: game,
                symbol: Icons.grid_view_rounded,
                color: 0xffff375f,
                value: tr(
                  gameNames[selectedGame].$1,
                  gameNames[selectedGame].$2,
                ),
                onTap: () => open(
                  game,
                  () => choice(selectedGame, [
                    for (final item in gameNames) tr(item.$1, item.$2),
                  ], (i) => changeAppearance(gameIndex: i)),
                ),
              ),
          ]),
          _Note(
            tr(
              'Игра отображается под порталом на главном экране.',
              'The game appears below the portal on the home screen.',
            ),
          ),
        ],
      );
    },
  );
}

class _DirectRU extends StatefulWidget {
  const _DirectRU();
  @override
  State<_DirectRU> createState() => _DirectRUState();
}

class _DirectRUState extends State<_DirectRU> {
  bool? enabled;
  bool busy = false, supported = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        supported =
            await const MethodChannel('neos/awg')
                .invokeMethod<bool>('canExclude') ??
            false;
      } catch (_) {
        supported = false;
      }
    }
    if (mounted) {
      setState(() => enabled = prefs.getBool('neos.directRU') ?? false);
    }
  }

  Future<void> toggle() async {
    if (busy || enabled == null) return;
    busy = true;
    try {
      final next = !enabled!;
      final ok = await (await SharedPreferences.getInstance()).setBool(
        'neos.directRU',
        next,
      );
      if (ok && mounted) setState(() => enabled = next);
    } finally {
      busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (enabled == null) return const SizedBox.shrink();
    if (!supported && enabled != true) {
      return _Note(
        tr(
          'Для прямого доступа к российским сетям нужен Android 13 или новее.',
          'Direct routing for Russian networks requires Android 13 or later.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Group([
          _Row(
            label: tr('Сети РФ напрямую', 'Direct RU networks'),
            symbol: Icons.call_split_rounded,
            color: 0xff398bff,
            toggle: enabled!,
            onTap: toggle,
          ),
        ]),
        _Note(
          tr(
            'Сайты и приложения на российских IP увидят ваш обычный IP. Остальной трафик идёт через VPN. Для применения переподключитесь через портал НЕОСЬ.',
            'Russian IP destinations see your real IP. Other traffic uses the VPN. Reconnect in NEOS to apply.',
          ),
        ),
      ],
    );
  }
}

class _LiveActivitySwitch extends StatefulWidget {
  const _LiveActivitySwitch();

  @override
  State<_LiveActivitySwitch> createState() => _LiveActivitySwitchState();
}

class _LiveActivitySwitchState extends State<_LiveActivitySwitch> {
  bool? _enabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final enabled = await LiveActivityPreference.read();
    if (mounted && enabled != null) setState(() => _enabled = enabled);
  }

  Future<void> _toggle() async {
    final old = _enabled;
    if (_saving || old == null) return;
    _saving = true;
    final next = await LiveActivityPreference.write(!old);
    _saving = false;
    if (mounted && next != null) setState(() => _enabled = next);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    if (enabled == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: _Group([
        _Row(
          label: tr('Комета в Dynamic Island', 'Dynamic Island comet'),
          symbol: Icons.auto_awesome_rounded,
          color: 0xff009fba,
          toggle: enabled,
          onTap: _toggle,
        ),
      ]),
    );
  }
}

class _Page extends StatefulWidget {
  const _Page({required this.title, required this.body, this.root = false});
  final String title;
  final List<Widget> body;
  final bool root;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final _scroll = ScrollController();
  int? _dismissPointer;
  Offset? _dismissStart;

  void _startDismiss(PointerDownEvent event) {
    if (_dismissPointer != null) {
      _dismissPointer = null;
      _dismissStart = null;
      return;
    }
    if (ModalRoute.of(context)?.isCurrent != true ||
        !_scroll.hasClients ||
        _scroll.position.extentBefore > 0) {
      return;
    }
    _dismissPointer = event.pointer;
    _dismissStart = event.position;
  }

  void _cancelDismiss(PointerEvent event) {
    if (_dismissPointer != event.pointer) return;
    _dismissPointer = null;
    _dismissStart = null;
  }

  void _endDismiss(PointerUpEvent event) {
    if (_dismissPointer != event.pointer) return;
    final travel = event.position - _dismissStart!;
    _cancelDismiss(event);
    if (travel.dy >= 96 &&
        travel.dy > travel.dx.abs() * 1.5 &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = _buildScaffold(context);
    if (!widget.root) return page;
    // Observe the drag without competing with ListView in the gesture arena.
    return Listener(
      onPointerDown: _startDismiss,
      onPointerUp: _endDismiss,
      onPointerCancel: _cancelDismiss,
      child: page,
    );
  }

  Widget _buildScaffold(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Align(
              alignment: widget.root
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: _blue,
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.root ? 20 : 8,
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!widget.root)
                      const Icon(Icons.arrow_back_ios_new_rounded, size: 21),
                    Flexible(
                      child: Text(
                        widget.root
                            ? tr('Готово', 'Done')
                            : tr(' Настройки', ' Settings'),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: widget.root
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(17, 0, 17, 28),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(3, 0, 3, widget.root ? 0 : 24),
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.8,
                    ),
                  ),
                ),
                ...widget.body,
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 26, 10, 7),
    child: Text(
      label.toUpperCase(),
      style: const TextStyle(
        color: _secondary,
        fontSize: 13,
        letterSpacing: .2,
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 7, 12, 0),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, color: _secondary, height: 1.32),
    ),
  );
}

class _Group extends StatelessWidget {
  const _Group(this.rows);
  final List<_Row> rows;
  @override
  Widget build(BuildContext context) => Material(
    color: _panel,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0)
            Divider(
              height: .5,
              thickness: .5,
              indent: row.symbol == null && row.swatch == null ? 16 : 56,
              color: const Color(0xff414145),
            ),
          row,
        ],
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.onTap,
    this.symbol,
    this.swatch,
    this.color,
    this.value,
    this.checked,
    this.toggle,
  });
  final String label;
  final VoidCallback onTap;
  final Color? swatch;
  final IconData? symbol;
  final int? color;
  final String? value;
  final bool? checked, toggle;
  @override
  Widget build(BuildContext context) {
    final stacked =
        MediaQuery.textScalerOf(context).scale(17) > 19 ||
        MediaQuery.sizeOf(context).width < 375;
    final name = Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 17,
        letterSpacing: -.2,
      ),
    );
    final detail = Text(
      value ?? '',
      style: TextStyle(color: _secondary, fontSize: stacked ? 15 : 16),
    );
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 53),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              if (symbol != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Color(color!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(symbol, size: 21, color: Colors.white),
                ),
                const SizedBox(width: 12),
              ],
              if (swatch != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: swatch,
                    border: Border.all(color: Colors.white30),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: stacked && value != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [name, detail],
                      )
                    : name,
              ),
              if (!stacked && value != null) ...[
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .33,
                  ),
                  child: detail,
                ),
              ],
              if (toggle != null)
                CupertinoSwitch(value: toggle!, onChanged: (_) => onTap())
              else if (checked == null) ...[
                const SizedBox(width: 6),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Color(0xff77777c),
                  size: 15,
                ),
              ] else if (checked!)
                const Icon(Icons.check_rounded, color: _blue),
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelLink extends StatelessWidget {
  const _PanelLink({required this.inbox});
  final PhoneProfiles inbox;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: inbox,
    builder: (_, child) => Material(
      color: _panel,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (inbox.paired) ...[
              const Align(
                alignment: Alignment.centerLeft,
                child: Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xff30d158),
                  size: 34,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr('Приложение привязано', 'App linked'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (inbox.email.isNotEmpty) ...[
                const SizedBox(height: 8),
                SelectableText(
                  inbox.email,
                  style: const TextStyle(color: _secondary, fontSize: 17),
                ),
              ],
            ] else ...[
              if (inbox.busy) const LinearProgressIndicator(),
              PanelRegistration(inbox: inbox),
              if (inbox.message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    inbox.message!,
                    style: const TextStyle(color: Color(0xff99ddff)),
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}
