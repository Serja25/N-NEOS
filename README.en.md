<p align="center"><img src="assets/branding/neos-portal-icon-1024.png" width="104" alt="NEOS"></p>
<h1 align="center">НЕОСЬ · NEOS</h1>
<p align="center"><b>Android &nbsp; · &nbsp; iPhone &nbsp; · &nbsp; Windows</b><br>WireGuard &nbsp; / &nbsp; AmneziaWG</p>
<p align="center"><a href="README.md">Русский</a> &nbsp; · &nbsp; <a href="https://github.com/Serja25/N-NEOS/releases">Releases</a> &nbsp; · &nbsp; <a href="https://neos-panel.duckdns.org/guide/index.html">Video guides (RU)</a> &nbsp; · &nbsp; <a href="docs/BUILD.md">Build</a></p>

NEOS pairs VPN clients with a web panel. An administrator assigns a separate profile to each device. The client lets you retrieve that profile, select a server and connect over WG or AWG.

> I’m a beginner developer learning by building NEOS. I’d love to hear which device you tried it on, where you got stuck and what helped you get going.

## Download a test build

| Device | Download | Before installing | Video (RU) |
|---|---|---|---|
| Android · 31 | [APK](https://github.com/Serja25/N-NEOS/releases/download/v1.0.18-build34/NEOS-Android-1.0.15-31.apk) | Debug-signed for testing. | [Android](https://neos-panel.duckdns.org/guide/android.mp4) |
| iPhone · 31 | [IPA](https://github.com/Serja25/N-NEOS/releases/download/v1.0.18-build34/NEOS-iPhone-Build-31-unsigned.ipa) | iOS 16+. Sign the app and Packet Tunnel extension with Network Extension entitlements. | [iPhone](https://neos-panel.duckdns.org/guide/iphone.mp4) |
| Windows x64 · 34 | [MSI](https://github.com/Serja25/N-NEOS/releases/download/v1.0.18-build34/NEOS-Setup-1.0.18-34-x64.msi) | No Authenticode signature. Installing the service requires administrator approval. | [Windows](https://neos-panel.duckdns.org/guide/windows.mp4) |

[SHA-256](https://github.com/Serja25/N-NEOS/releases/download/v1.0.18-build34/SHA256SUMS.txt) · [Changes](CHANGELOG.md) · [MPL-2.0](LICENSE)

You need an active profile. Downloads do not include VPN access. Videos show earlier screens. Once the Windows service is installed, normal connections no longer require repeated elevation.

## First connection

1. Open Profiles. Send the device ID privately to your panel administrator.
2. Refresh the list after the administrator sends the profile. Mobile users can also scan a profile QR code.
3. Select a server in the upper left, check the protocol and press the connection portal. Accept the system VPN prompt on first use.
4. Open a website and check for incoming traffic. If pages fail to load, disconnect and compare.

**Direct routing for Russian networks** sends traffic to listed IP ranges outside the tunnel. Reconnect after changing this setting. Requests from one app can take different routes because matching is by IP address. A VPN on your router still applies.

![Windows client preview](docs/media/windows.png)

<details>
<summary>Illustrated guide frames for Android and iPhone</summary>
<img src="docs/media/android.jpg" width="48%" alt="Android"> <img src="docs/media/iphone.jpg" width="48%" alt="iPhone">
</details>

## Project map

| Component | Source |
|---|---|
| Flutter · Dart | [UI & VPN](lib/features/vpn/) · [Android](android/) · [iOS](ios/) |
| Windows · WPF & Go | [Desktop](desktop/) |
| Device management and updates | [Web](admin-web/) · [Node.js](backend/) |
| Routing | [Python](docs/routes.py) · [CIDR](assets/routing/ru-routes.txt) |

[Contribute](CONTRIBUTING.md) · [Roadmap](ROADMAP.md) · [Privacy](PRIVACY.md) · [Security](SECURITY.md)

## License


Собственный исходный код НЕОСЬ в этом репозитории распространяется по [Mozilla Public License 2.0](LICENSE) (SPDX `MPL-2.0`), если для конкретного файла не указано иное. Лицензия на код не предоставляет прав на товарные знаки, логотипы и фирменную графику НЕОСЬ.

Original NEOS source code in this repository is licensed under the [Mozilla Public License 2.0](LICENSE) unless a file states otherwise. This grant excludes NEOS trademarks, logos and brand artwork. Third-party components, fonts and other assets retain their respective licenses. See [WireGuard notices](ios/awg/LICENSE), [COPYING](ios/awg/COPYING) and the [Manrope font license](public-site/LICENSE).

This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0. If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.
