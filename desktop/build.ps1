$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
$driver='vendor-driver/wintun/bin/amd64/wintun.dll'
if(!(Test-Path $driver)){
 if(!(Test-Path wintun.zip)){Invoke-WebRequest 'https://www.wintun.net/builds/wintun-0.14.1.zip' -OutFile wintun.zip}
 if((Get-FileHash wintun.zip).Hash -ne '07C256185D6EE3652E09FA55C0B673E2624B565E02C4B9091C79CA7D2F24EF51'){throw 'Driver archive'}
 Expand-Archive wintun.zip vendor-driver
}
if((Get-FileHash $driver).Hash -ne 'E5DA8447DC2C320EDC0FC52FA01885C103DE8C118481F683643CACC3220DAFCE'){throw 'Wintun hash'}
$fx="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$logo=(Resolve-Path windows-portal.png).Path
Add-Type -AssemblyName System.Drawing
$img=[Drawing.Image]::FromFile("$PSScriptRoot\windows-portal.png")
$sizes=16,20,24,32,40,48,64,96,128,256
$stream=[IO.BinaryWriter]::new([IO.File]::Create("$PSScriptRoot\NEOS.ico"))
try {
 $stream.Write([byte[]](0,0,1,0,$sizes.Count,0))
 $offset=6+16*$sizes.Count
 foreach($size in $sizes){
  $ico=[Drawing.Bitmap]::new($size,$size,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g=[Drawing.Graphics]::FromImage($ico)
  $g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.DrawImage($img,0,0,$size,$size)
  $g.Dispose()
  $mem=[IO.MemoryStream]::new()
  $ico.Save($mem,[Drawing.Imaging.ImageFormat]::Png)
  $dim=$size%256
  $stream.Write([byte[]]($dim,$dim,0,0,1,0,32,0))
  $stream.Write([int]$mem.Length)
  $stream.Write([int]$offset)
  $next=$stream.BaseStream.Position
  $stream.BaseStream.Position=$offset
  $stream.Write($mem.ToArray())
  $offset+=$mem.Length
  $stream.BaseStream.Position=$next
  $ico.Dispose();$mem.Dispose()
 }
} finally {$stream.Dispose();$img.Dispose()}
go test .
if($LASTEXITCODE){throw 'VPN checks failed'}
go build -trimpath -ldflags '-s -w' -o engine.exe .
if($LASTEXITCODE){throw 'Go build failed'}
$m=go env GOMODCACHE
$notices=@('vendor-driver/wintun/LICENSE.txt',"$m/github.com/amnezia-vpn/amneziawg-windows/v3@v3.1.20260814/README.md","$m/github.com/amnezia-vpn/amneziawg-go/v3@v3.1.20260814/LICENSE","$(go env GOROOT)/LICENSE")
$notices+=go list -deps -f '{{with .Module}}{{.Dir}}{{end}}' . | Sort-Object -Unique | Where-Object {$_ -match 'golang\.'} |ForEach-Object {Join-Path $_ 'LICENSE'}
$notices |ForEach-Object {Get-Content $_ -Raw} |Set-Content -Encoding utf8 Notices.txt
& "$fx/csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /utf8output /codepage:65001 /win32icon:NEOS.ico /out:NEOS.exe "/lib:$fx\WPF" /r:WindowsBase.dll,PresentationCore.dll,PresentationFramework.dll,System.Xaml.dll,System.Security.dll,System.Web.Extensions.dll,System.Drawing.dll,System.Windows.Forms.dll /resource:Main.xaml,ui "/resource:$logo,logo" /resource:Notices.txt,notices App.cs Updates.cs
if($LASTEXITCODE){throw 'C# build failed'}
$check=Start-Process -FilePath "$PSScriptRoot\NEOS.exe" -ArgumentList '/test' -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru -Wait -RedirectStandardError "$PSScriptRoot\test.log"
if($check.ExitCode -ne 0){Get-Content test.log -First 10;throw "Smoke test failed $($check.ExitCode)"}
'EXE SELF-TEST OK'
