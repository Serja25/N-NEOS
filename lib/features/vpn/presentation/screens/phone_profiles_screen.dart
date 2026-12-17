import 'package:neos/core/appearance.dart';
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
            _scanned
                ? tr('QR-код считан', 'QR scanned')
                : tr('Привязка по почте', 'Pair by email'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (!inbox.paired) ...[
            Text(
              tr(
                'Укажите почту один раз. Администратор увидит ваш iPhone и сможет отправлять на него профили.',
                'Enter your email once. Your administrator can then see this iPhone and send profiles to it.',
              ),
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
              decoration: InputDecoration(
                labelText: tr('Электронная почта', 'Email address'),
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
                  ? tr(
                      'Администратор увидит приложение, устройство, сервер, время активации, страну и примерный город по IP. GPS не используется.',
                      'Your administrator will see the app, device, server, activation time, country and approximate city based on IP. GPS is not used.',
                    )
                  : tr(
                      'В этом QR-коде нет отметки НЕОСЬ. Телефон появится в панели, а профиль сохранится на iPhone без данных о месте активации.',
                      'This QR has no НЕОСЬ receipt. The phone will appear in the panel without an activation location.',
                    ),
              style: const TextStyle(color: Color(0xffb5c3de), height: 1.45),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: inbox.busy ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: palettes[palette].$3,
              foregroundColor: Colors.black,
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(
              _scanned
                  ? tr('Сохранить профиль', 'Save profile')
                  : tr('Привязать iPhone', 'Pair iPhone'),
            ),
          ),
          if (!_scanned)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                tr('Есть код из панели?', 'Have a pairing code?'),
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
                  decoration: InputDecoration(
                    labelText: tr('Код привязки', 'Pairing code'),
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
                  child: Text(tr('Привязать по коду', 'Pair with code')),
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
        title: Text(
          _scanned ? tr('Активация', 'Activation') : tr('Профили', 'Profiles'),
        ),
        backgroundColor: const Color(0xff08080e),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: inbox,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
            children: [
              Text(
                tr('НЕОСЬ   /   ПРОФИЛИ', 'НЕОСЬ   /   PROFILES'),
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
                  Text(
                    tr(
                      'Номер устройства · ${inbox.deviceId}',
                      'Device ID · ${inbox.deviceId}',
                    ),
                  ),
                TextButton.icon(
                  onPressed: inbox.busy ? null : () => inbox.sync(),
                  icon: const Icon(Icons.refresh),
                  label: Text(tr('Обновить профили', 'Refresh profiles')),
                ),
                if (inbox.profiles.isEmpty && !inbox.busy)
                  Text(
                    tr(
                      'Пока нет профилей. Попросите администратора отправить профиль на этот iPhone.',
                      'No profiles yet. Ask your administrator to send one to this iPhone.',
                    ),
                  ),
                for (final profile in inbox.profiles)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(profile['name'] as String),
                    subtitle: Text(
                      "${profile['awg'] == null ? 'WG' : 'AWG'} · ${profile['server']} · ${profile['endpoint']}",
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
                          title: Text(
                            tr('Сохранённый QR-профиль', 'Saved QR profile'),
                          ),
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
                  label: Text(tr('Сканировать QR-код', 'Scan QR code')),
                ),
                const SizedBox(height: 18),
                Text(
                  tr(
                    'Получение профиля не меняет подключение. Для смены профиля сначала отключите VPN.',
                    'Receiving a profile keeps your connection unchanged. Disconnect VPN before switching profiles.',
                  ),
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
