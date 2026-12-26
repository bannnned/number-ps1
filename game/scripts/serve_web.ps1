# Локальный сервер для веб-сборки (порт 8321).
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$dir = Join-Path $root "builds\web"
if (-not (Test-Path $dir)) { Write-Error "Нет веб-сборки: $dir. Сначала scripts/build.ps1 -Target web" }
python -m http.server 8321 --directory $dir --bind 127.0.0.1
