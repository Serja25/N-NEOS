<p align="center"><img src="assets/branding/neos-portal-icon-1024.png" width="104" alt="NEOS"></p>
<h1 align="center">НЕОСЬ · NEOS</h1>
<p align="center"><b>Android &nbsp; · &nbsp; iPhone &nbsp; · &nbsp; Windows</b><br>WireGuard &nbsp; / &nbsp; AmneziaWG</p>
<p align="center"><a href="README.en.md">English</a> &nbsp; · &nbsp; <a href="https://github.com/Serja25/N-NEOS/releases">Все версии</a> &nbsp; · &nbsp; <a href="https://neos-panel.duckdns.org/guide/index.html">Видеоинструкции</a> &nbsp; · &nbsp; <a href="docs/BUILD.md">Сборка</a></p>

НЕОСЬ объединяет VPN-клиенты и веб-панель. Администратор выдаёт отдельный профиль каждому устройству. В приложении можно получить профиль, выбрать сервер и подключиться через WG или AWG.

> Я начинающий разработчик. Учусь на практике, развивая НЕОСЬ. Буду рад, если вы расскажете, на каком устройстве пробовали приложение, где запутались и что помогло разобраться.

## Скачать тестовую сборку

| Устройство | Файл | Перед установкой | Видео |
|---|---|---|---|
| Android · 31 | [APK](https://github.com/Serja25/N-NEOS/releases/download/v1.0.18-build34/NEOS-Android-1.0.15-31.apk) | Отладочная подпись. Для тестирования. | [Android](https://neos-panel.duckdns.org/guide/android.mp4) |
| iPhone · 31 | [IPA](https://github.com/Serja25/N-NEOS/releases/download/v1.0.18-build34/NEOS-iPhone-Build-31-unsigned.ipa) | iOS 16+. Подпишите приложение и расширение Packet Tunnel с правами Network Extension. | [iPhone](https://neos-panel.duckdns.org/guide/iphone.mp4) |
| Windows x64 · 34 | [MSI](https://github.com/Serja25/N-NEOS/releases/download/v1.0.18-build34/NEOS-Setup-1.0.18-34-x64.msi) | Без подписи Authenticode. Для установки службы нужны права администратора. | [Windows](https://neos-panel.duckdns.org/guide/windows.mp4) |

[SHA-256](https://github.com/Serja25/N-NEOS/releases/download/v1.0.18-build34/SHA256SUMS.txt) · [Изменения](CHANGELOG.md) · [MPL-2.0](LICENSE)

Для подключения нужен действующий профиль. Установочные файлы не содержат доступа к VPN. В видео показаны предыдущие версии интерфейса. В Windows после установки службы обычное подключение не требует повторного подтверждения.

## Первое подключение

1. Откройте раздел профилей. Сообщите номер устройства администратору своей панели по личному каналу.
2. После отправки профиля нажмите «Обновить». На телефоне также можно отсканировать QR-код профиля.
3. Выберите сервер в левом верхнем углу. Проверьте протокол и нажмите на портал подключения. Подтвердите системный запрос при первом запуске VPN.
4. Откройте сайт и проверьте, растёт ли объём полученных данных. Если сайты не открываются, отключите VPN и сравните результат.

**«Сети РФ напрямую»** отправляет трафик к адресам из встроенного списка в обход туннеля. После изменения переподключитесь. Список учитывает IP-адреса, поэтому разные запросы одного приложения могут идти разными путями. VPN на роутере продолжит действовать.

![Предпросмотр клиента Windows](docs/media/windows.png)

<details>
<summary>Кадры из видеоинструкций для Android и iPhone</summary>
<img src="docs/media/android.jpg" width="48%" alt="Android"> <img src="docs/media/iphone.jpg" width="48%" alt="iPhone">
</details>

## Как устроен проект

| Компонент | Исходники |
|---|---|
| Flutter · Dart | [UI & VPN](lib/features/vpn/) · [Android](android/) · [iOS](ios/) |
| Windows · WPF & Go | [Desktop](desktop/) |
| Управление устройствами и обновлениями | [Web](admin-web/) · [Node.js](backend/) |
| Маршрутизация | [Python](docs/routes.py) · [CIDR](assets/routing/ru-routes.txt) |

[Как помочь](CONTRIBUTING.md) · [Планы](ROADMAP.md) · [Обработка данных](PRIVACY.md) · [Безопасность](SECURITY.md)

## Лицензия


Собственный исходный код НЕОСЬ в этом репозитории распространяется по [Mozilla Public License 2.0](LICENSE) (SPDX `MPL-2.0`), если для конкретного файла не указано иное. Лицензия на код не предоставляет прав на товарные знаки, логотипы и фирменную графику НЕОСЬ.

Original NEOS source code in this repository is licensed under the [Mozilla Public License 2.0](LICENSE) unless a file states otherwise. This grant excludes NEOS trademarks, logos and brand artwork. Third-party components, fonts and other assets retain their respective licenses. See [WireGuard notices](ios/awg/LICENSE), [COPYING](ios/awg/COPYING) and the [Manrope font license](public-site/LICENSE).

This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.
