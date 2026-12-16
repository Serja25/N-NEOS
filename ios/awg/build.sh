#!/bin/bash
# api-apple.go from amnezia-vpn/amneziawg-apple 3bca528aca844bbe6b665d8ab5c6724cd261fd54
# Only the WireGuard-compatible C bridge is used. See COPYING and LICENSE.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
dest="$here/../WireGuardTunnelKit/WireGuardKitGo.xcframework/ios-arm64/libwg-go.a"
test -f "$dest"
work="$(mktemp -d)"
git clone -q --depth 1 --branch v3.1.20261116 https://github.com/amnezia-vpn/amneziawg-go.git "$work/engine"
cd "$work/engine"
test "$(git rev-parse HEAD)" = 08fe3d33bbb116be09a6183d02609311b8b0c9e8
mkdir neosbridge
cp "$here/api-apple.go" neosbridge/
export GOOS=ios GOARCH=arm64 CGO_ENABLED=1
export CC="$(xcrun --sdk iphoneos -f clang)"
export CGO_CFLAGS="-isysroot $(xcrun --sdk iphoneos --show-sdk-path) -arch arm64 -miphoneos-version-min=15.0"
export CGO_LDFLAGS="$CGO_CFLAGS"
go build -mod=readonly -trimpath -buildvcs=false -buildmode=c-archive -ldflags=-w -o "$work/libwg-go.a" ./neosbridge
xcrun lipo -verify_arch arm64 "$work/libwg-go.a"
cp "$work/libwg-go.a" "$dest"
