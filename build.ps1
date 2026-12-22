param([switch]$Compile)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
Set-Location $PSScriptRoot
if (!$Compile) {
    $env:Path="$PSScriptRoot/../../tools/xmake;$env:Path"
    xmake -y EyebotHorizon
    return
}
$pc=$env:PAPYRUS_COMPILER
$stage="$PSScriptRoot/build/package"
New-Item -Type Directory -Force -Path "$stage/Scripts","$stage/Docs/EyebotHorizon","build/source"|Out-Null
python -B mcm.py
python -B plugin.py "$env:FO4_DATA/Fallout4.esm" $stage
Copy-Item README.md "$stage/Docs/EyebotHorizon"
Copy-Item Compile.cs build/source -Force
Push-Location build/source
try {
    & "$env:WINDIR/Microsoft.NET/Framework/v4.0.30319/csc.exe" /nologo /platform:x86 "/reference:$pc/PCompiler.dll" /out:Compile.exe Compile.cs
    & ./Compile.exe $pc "$PWD;$PSScriptRoot/api;$env:PAPYRUS_IMPORTS" EHL_Controller
    $path="$PWD/EHL_Controller.pas"
    $asm=[IO.File]::ReadAllText($path) -replace '(?m)^  \.source "[^"]*"', '  .source "EHL_Controller.psc"' -replace '(?m)^  \.user "[^"]*"', '  .user "Luguode-Rogue"' -replace '(?m)^  \.computer "[^"]*"', '  .computer "FO4"'
    [IO.File]::WriteAllText($path,$asm)
    & "$pc/PapyrusAssembler.exe" EHL_Controller
    Copy-Item EHL_Controller.pex "$stage/Scripts"
} finally {Pop-Location}
