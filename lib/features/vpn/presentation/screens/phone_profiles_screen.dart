import 'package:material_ui/material_ui.dart';

import '../../data/phone_profiles.dart';
import '../../data/vpn_service.dart';

class PhoneProfilesScreen extends StatefulWidget {
  final PhoneProfiles inbox;
  final String? qrProfile;
  const PhoneProfilesScreen({super.key, required this.inbox, this.qrProfile});

  @override
  State<PhoneProfilesScreen> createState() => _PhoneProfilesScreenState();
}

class _PhoneProfilesScreenState extends State<PhoneProfilesScreen> {
  final _email = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool get _scanned => widget.qrProfile != null;

  Future<void> _submit() async {
    if (widget.inbox.busy || (_form.currentState?.validate() == false)) return;
    FocusScope.of(context).unfocus();
    final ok = await widget.inbox.enroll(
      address: _email.text,
      qrProfile: widget.qrProfile,
    );
    if (!mounted || !ok) return;
    _email.clear();
    if (_scanned) Navigator.of(context).pop(true);
  }

  Widget _registration(PhoneProfiles inbox) {
    final hasReceipt = widget.qrProfile?.contains('# NEOS-QR:') ?? false;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _scanned ? 'QR-код считан' : 'Привязка по почте',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (!inbox.paired) ...[
            const Text(
              'Укажите почту один раз. Администратор увидит ваш iPhone и сможет отправлять на него профили.',
              style: TextStyle(color: Color(0xffc7c7dc), height: 1.4),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              readOnly: inbox.busy,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              validator: PhoneProfiles.validateEmail,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Электронная почта',
                hintText: 'name@example.com',
                errorMaxLines: 2,
                border: OutlineInputBorder(),
              ),
            ),
          ] else
            Text(inbox.email.isNotEmpty ? inbox.email : inbox.label),
          if (_scanned) ...[
            const SizedBox(height: 14),
            Text(
              hasReceipt
                  ? 'Администратор увидит приложение, устройство, сервер, время активации, страну и примерный город по IP. GPS не используется.'
                  : 'В этом QR-коде нет отметки НЕОСЬ. Телефон появится в панели, а профиль сохранится на iPhone без данных о месте активации.',
              style: const TextStyle(color: Color(0xffb5c3de), height: 1.45),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: inbox.busy ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xff7443dc),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(_scanned ? 'Сохранить профиль' : 'Привязать iPhone'),
          ),
          if (!_scanned)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                'Есть код из панели?',
                style: TextStyle(fontSize: 14),
              ),
              children: [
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
                OutlinedButton(
                  onPressed: inbox.busy
                      ? null
                      : () async {
                          await inbox.sync(code: _code.text);
                          if (mounted && inbox.paired) _code.clear();
                        },
                  child: const Text('Привязать по коду'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  final _code = TextEditingController();
  late final _saved = VPNService.savedQr();
  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inbox = widget.inbox;
    return Scaffold(
      backgroundColor: const Color(0xff08080e),
      appBar: AppBar(
        title: Text(_scanned ? 'Активация' : 'Профили'),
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
              if (_scanned || !inbox.paired) ...[
                _registration(inbox),
              ] else ...[
                Text(
                  inbox.label,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (inbox.email.isNotEmpty)
                  SelectableText(
                    inbox.email,
                    style: const TextStyle(color: Color(0xffb5c3de)),
                  ),
                if (inbox.deviceId.isNotEmpty &&
                    !inbox.label.contains(inbox.deviceId))
                  Text('Номер устройства · ${inbox.deviceId}'),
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
              if (!_scanned) ...[
                const Divider(height: 26),
                FutureBuilder<String?>(
                  future: _saved,
                  builder: (context, snapshot) => snapshot.hasData
                      ? ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Сохранённый QR-профиль'),
                          leading: const Icon(Icons.history),
                          onTap: inbox.busy
                              ? null
                              : () => Navigator.pop(context, snapshot.data),
                        )
                      : const SizedBox.shrink(),
                ),
                OutlinedButton.icon(
                  onPressed: inbox.busy
                      ? null
                      : () => Navigator.pop(context, 'scan'),
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Сканировать QR-код'),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Получение профиля не меняет подключение. Для смены профиля сначала отключите VPN.',
                  style: TextStyle(color: Color(0xffacacbd)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
