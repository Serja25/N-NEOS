param([string]$Source,[string]$Ndk='C:/Android/Sdk/ndk/28.2.13676358')
$ErrorActionPreference='Stop'
$src=(Resolve-Path $Source).Path
if ((git -C $src rev-parse HEAD) -ne '08fe3d33bbb116be09a6183d02609311b8b0c9e8') { throw 'Unexpected engine version' }
$dir=Join-Path $src 'neosandroid'
New-Item $dir -ItemType Directory -Force | Out-Null
Copy-Item "$PSScriptRoot/main.go","$PSScriptRoot/bridge.c" $dir
$bin="$Ndk/toolchains/llvm/prebuilt/windows-x86_64/bin"
$env:GOOS='android';$env:CGO_ENABLED='1';$env:CC="$bin/clang.exe"
$env:GOCACHE="$env:USERPROFILE/go/neos-cache"
$env:GOMODCACHE="$env:USERPROFILE/go/pkg/mod"
foreach ($spec in @('arm64-v8a arm64 aarch64-linux-android24','armeabi-v7a arm armv7a-linux-androideabi24','x86_64 amd64 x86_64-linux-android24')){
  $abi,$env:GOARCH,$target=$spec.Split(' ')
  $out=Join-Path $PSScriptRoot "../app/src/main/jniLibs/$abi"
  New-Item $out -ItemType Directory -Force | Out-Null
  $out=(Resolve-Path $out).Path
  $env:CGO_CFLAGS="--target=$target"
  $env:CGO_LDFLAGS="--target=$target -Wl,-z,max-page-size=16384"
  go -C $src build -p 5 -mod=readonly -trimpath -buildvcs=false -buildmode=c-shared -ldflags="-s -w" -o "$out/libneos.so" ./neosandroid
  if ($LASTEXITCODE) {throw 'Go build failed'}
  Move-Item -LiteralPath "$out/libneos.h" -Destination "$dir/$abi.h" -Force
  Write-Output "Built $abi"
}
