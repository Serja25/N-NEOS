# Локальная сборка · Build from source

Run commands from the repository root unless indicated. Use test profiles and your own service configuration. The Windows application lives in `desktop/`. The Flutter project at the repository root targets mobile.

## Flutter

Use Flutter stable and the target platform SDK. Windows hosts may require Developer Mode for plugin symlinks.

```sh
flutter pub get
dart analyze lib test
flutter test --no-pub
flutter build apk --release
```

Regenerate changed models with `dart run build_runner build --delete-conflicting-outputs` in a clean checkout. Use your own release signing configuration for distribution.

## iOS 16+

On macOS install Xcode, CocoaPods, Python 3 and Go. After resolving Flutter dependencies, follow [the build workflow](../codemagic.yaml).

```sh
export GOTOOLCHAIN=go1.26.0
python3 ios/prepare_tunnel.py
dart run build_runner build --delete-conflicting-outputs
(cd ios && pod install --repo-update)
flutter build ios --release --no-codesign
python3 ios/verify_tunnel.py build/ios/iphoneos/Runner.app
```

The preparation step uses a project-local tunnel module override. For on-device testing sign both targets with the matching Network Extension entitlements. Connect, background the app for two minutes, open a fresh page in Safari, check the exit address and disconnect. Reopen NEOS to verify the displayed state.

## Windows x64

Use Windows PowerShell, .NET Framework with WPF, Go as specified in [go.mod](../desktop/go.mod) and WiX 3 for MSI packaging. The build downloads and checks Wintun and runs a UI smoke test.

```powershell
Set-Location desktop
./build.ps1
go test -count=1 -v .
New-Item -ItemType Directory -Force out
./package.ps1 -WixDir "C:\Program Files (x86)\WiX Toolset v3.14\bin" -Output "$PWD\out"
```

Some tests need optional fixtures. For panel tests copy `desktop/air_fixture.mjs` next to `backend/server.mjs` in an isolated test checkout with dependencies installed. Set `NEOS_PANEL_TEST` to the absolute path of that copy. The signed installer test uses `NEOS_TEST_BUNDLE`. Never commit signing keys.

## Panel

Use Node.js 24 or 26 with native module build tools. See [backend setup](../backend/README.md).

```sh
node --check admin-web/app.js
cd backend
npm install
node --test
```

## Routing

Save the [RIPEstat response](https://stat.ripe.net/data/country-resource-list/data.json?resource=ru&v4_format=prefix) as a local JSON file outside the repository. Run `python3 docs/routes.py /path/to/ru.json` to compare it with all three tracked lists. A newer snapshot can differ. Use `--write` only for an intentional refresh and review the diff.

## Проверка загрузки · File verification

Compare the SHA-256 of your download with SHA256SUMS.txt from the same release. On Windows run `Get-FileHash -Algorithm SHA256 .\NEOS-Setup-1.0.18-34-x64.msi`. On macOS use `shasum -a 256 NEOS-iPhone-Build-31-unsigned.ipa` before signing.
