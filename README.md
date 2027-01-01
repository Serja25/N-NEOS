# НЕОСЬ

Мобильное приложение для подключения к WireGuard-серверам НЕОСЬ.

## Подключение профиля

1. В админ-панели у настроенного узла создайте профиль устройства и откройте его QR-код.
2. На главном экране НЕОСЬ нажмите «Сканировать QR» и наведите камеру на код.
3. Нажмите «Активировать защиту» и разрешите iOS добавить VPN-конфигурацию.
4. После подключения приложение покажет защищённый статус. В админ-панели устройство станет активным после получения сервером WireGuard handshake.

Конфигурация, включая приватный ключ профиля, хранится в защищённом хранилище устройства. Не публикуйте QR-код или файл `.conf`: ими можно подключиться к вашему VPN.

## iOS-сборка

В Xcode-проекте есть отдельное расширение Packet Tunnel. В исходной версии модуля 0.1.3 оно останавливается, если дольше 45 секунд не получает сигналы основного приложения. При сворачивании iOS может приостановить эти сигналы.

Обе сборки GitHub Actions запускают `ios/prepare_tunnel.py`. Скрипт проверяет версию исходников, готовит отдельную копию модуля в `.neos-ios/` и подключает её через `pubspec_overrides.yaml`. Общий кэш Flutter остаётся без изменений. Расширение работает независимо от окна НЕОСЬ. Пользователь по-прежнему может отключить VPN в приложении и в настройках iOS. Автоматический запуск после перезагрузки телефона не включён.

На Mac для локальной сборки выполните из корня проекта:

```sh
flutter pub get
python3 ios/prepare_tunnel.py
flutter build ios --release
python3 ios/verify_tunnel.py build/ios/iphoneos/Runner.app
```

Для проверки фоновой работы подключите VPN из НЕОСЬ, сверните приложение и спустя две минуты откройте новую страницу в Safari. Проверьте статус VPN и выходной адрес. Вернитесь в НЕОСЬ и отключите VPN вручную. После повторного открытия приложение должно показать, что защита выключена.

Для запуска VPN на iPhone необходимы iOS 16 или новее и подпись Apple Developer с разрешением Network Extension для приложения и Packet Tunnel. Текущая CI-команда `flutter build ios --release --no-codesign` проверяет компиляцию и формирует неподписанную сборку; установить её на iPhone для проверки VPN без подписи нельзя. Не отправляйте сертификаты и пароли в чат или GitHub-код.

На Windows установленную iOS-сборку нельзя собрать локально: проект нужно собирать в macOS/Xcode или через GitHub Actions.

## Лицензия / License

Собственный исходный код НЕОСЬ в этом репозитории распространяется по [Mozilla Public License 2.0](LICENSE) (SPDX `MPL-2.0`), если для конкретного файла не указано иное. Лицензия на код не предоставляет прав на товарные знаки, логотипы и фирменную графику НЕОСЬ.

Original NEOS source code in this repository is licensed under the [Mozilla Public License 2.0](LICENSE) unless a file states otherwise. This grant excludes NEOS trademarks, logos and brand artwork. Third-party components, fonts and other assets retain their respective licenses. See [WireGuard notices](ios/awg/LICENSE), [COPYING](ios/awg/COPYING) and the [Manrope font license](public-site/LICENSE).

This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.
