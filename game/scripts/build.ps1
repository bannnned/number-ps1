# Сборка релизных версий: -Target windows|web|all. Требует установленных экспорт-шаблонов.
param(
  [ValidateSet("windows","web","all")]
  [string]$Target = "all"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)   # nomer/
$proj = Split-Path -Parent $PSScriptRoot                        # nomer/game/
$godotMono = "C:\Users\BANNED\Desktop\Godot_v4.4-stable_mono_win64\Godot_v4.4-stable_mono_win64_console.exe"
$godotStd  = Join-Path $root "tools\godot-standard\Godot_v4.4-stable_win64_console.exe"

function Export-Preset([string]$Preset, [string]$OutFile, [string]$Editor) {
  $outDir = Split-Path -Parent $OutFile
  if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }
  & $Editor --headless --path $proj --export-release $Preset $OutFile
  if ($LASTEXITCODE -ne 0) { throw "EXPORT FAILED: $Preset" }
  Write-Host "OK: $OutFile"
}

switch ($Target) {
  "windows" { Export-Preset "Windows" (Join-Path $proj "..\builds\windows\nomer.exe") $godotMono }
  "web"     { Export-Preset "Web"     (Join-Path $proj "..\builds\web\index.html")   $godotStd }
  "all" {
    Export-Preset "Windows" (Join-Path $proj "..\builds\windows\nomer.exe") $godotMono
    Export-Preset "Web"     (Join-Path $proj "..\builds\web\index.html")   $godotStd
  }
}
