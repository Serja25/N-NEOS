# НЕОСЬ для Android

Версия 1.0.4 (20) использует библиотеку AmneziaWG для профилей AWG и автоматического режима. Для отдельных профилей WG используется штатный модуль WireGuard. Приложение запрашивает разрешение Android на запуск VPN. При остановке службы туннель закрывается.

Для повторной сборки нативных библиотек в Windows нужны Go, Git и Android NDK. Из корня проекта выполните в PowerShell

```powershell
git clone --branch v3.1.20261116 --depth 1 https://github.com/amnezia-vpn/amneziawg-go.git ../neos-engine
./android/neos/build.ps1 -Source ../neos-engine -Ndk C:/Android/Sdk/ndk/28.2.13676358
flutter build apk --release --build-name=1.0.4 --build-number=20
```

Сценарий проверяет версию исходников движка (08fe3d33bbb116be09a6183d02609311b8b0c9e8). Используйте отдельную чистую копию репозитория. Текущая конфигурация Gradle использует локальную подпись Android Debug для совместимости с предыдущими тестовыми сборками.
