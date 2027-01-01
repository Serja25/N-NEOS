param([Parameter(Mandatory=$true)][string]$WixDir,[Parameter(Mandatory=$true)][string]$Output)
$ErrorActionPreference="Stop"
Set-Location $PSScriptRoot
& "$WixDir/candle.exe" -nologo -arch x64 -out "$Output/setup.wixobj" setup.wxs
if($LASTEXITCODE){throw "Installer compile error"}
& "$WixDir/light.exe" -nologo -ext "$WixDir/WixUIExtension.dll" -cultures:ru-ru -out "$Output/NEOS-Setup-1.0.18-34-x64.msi" "$Output/setup.wixobj"
if($LASTEXITCODE){throw "Installer link error"}
