import 'package:material_ui/material_ui.dart';

import '../../data/phone_profiles.dart';
import '../../data/vpn_service.dart';

class PhoneProfilesScreen extends StatefulWidget {
  final PhoneProfiles inbox;
  const PhoneProfilesScreen({super.key, required this.inbox});

  @override
  State<PhoneProfilesScreen> createState() => _PhoneProfilesScreenState();
}

class _PhoneProfilesScreenState extends State<PhoneProfilesScreen> {
  final _code = TextEditingController();
  late final _saved = VPNService.savedQr();
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inbox = widget.inbox;
    return Scaffold(
      backgroundColor: const Color(0xff08080e),
      appBar: AppBar(
        title: const Text('Профили'),
        backgroundColor: const Color(0xff08080e),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: inbox,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
            children: [
              const Text(
                'НЕОСЬ   /   WIREGUARD',
                style: TextStyle(color: Color(0xff8adffc), letterSpacing: 2),
              ),
              const SizedBox(height: 18),
              if (inbox.busy) const LinearProgressIndicator(),
              if (!inbox.paired) ...[
                const Text(
                  'Введите одноразовый код из панели администратора. Он действует 10 минут.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _code,
                  enabled: !inbox.busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 16,
                  decoration: const InputDecoration(
                    labelText: 'Код привязки',
                    hintText: 'XXXX XXXX XXXX',
                    border: OutlineInputBorder(),
                  ),
                ),
                FilledButton(
                  onPressed: inbox.busy
                      ? null
                      : () async {
                          await inbox.sync(code: _code.text);
                          if (mounted && inbox.paired) _code.clear();
                        },
                  child: const Text('Привязать iPhone'),
                ),
              ] else ...[
                Text(
                  inbox.label,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton.icon(
                  onPressed: inbox.busy ? null : () => inbox.sync(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Обновить профили'),
                ),
                if (inbox.profiles.isEmpty && !inbox.busy)
                  const Text(
                    'Пока нет профилей. Попросите администратора отправить профиль на этот iPhone.',
                  ),
                for (final profile in inbox.profiles)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(profile['name'] as String),
                    subtitle: Text(
                      "${profile['server']} · ${profile['endpoint']}",
                    ),
                    leading: const Icon(
                      Icons.vpn_key_outlined,
                      color: Color(0xffbc8aff),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: inbox.busy
                        ? null
                        : () => Navigator.pop(
                            context,
                            inbox.configuration(profile),
                          ),
                  ),
              ],
              if (inbox.message != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  child: Text(
                    inbox.message!,
                    style: const TextStyle(color: Color(0xff99ddff)),
                  ),
                ),
              const Divider(height: 36),
              FutureBuilder<String?>(
                future: _saved,
                builder: (context, snapshot) => snapshot.hasData
                    ? ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Сохранённый QR-профиль'),
                        leading: const Icon(Icons.history),
                        onTap: () => Navigator.pop(context, snapshot.data),
                      )
                    : const SizedBox.shrink(),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, 'scan'),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Сканировать QR-код'),
              ),
              const SizedBox(height: 18),
              const Text(
                'Получение профиля не меняет подключение. Для смены профиля сначала отключите VPN.',
                style: TextStyle(color: Color(0xffacacbd)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
