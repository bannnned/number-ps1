# Импорт ресурсов + дымовой тест: сборка, запуск, лог. Цикл агента: правка -> этот скрипт -> чтение логов.
param([string]$TestScene = "m0")

$godot = "C:\Users\BANNED\Desktop\Godot_v4.4-stable_mono_win64\Godot_v4.4-stable_mono_win64_console.exe"
$proj = Split-Path -Parent $PSScriptRoot

Write-Host "== IMPORT =="
& $godot --headless --path $proj --import
if ($LASTEXITCODE -ne 0) { Write-Host "IMPORT FAILED"; exit $LASTEXITCODE }

Write-Host "== RUN TEST: $TestScene =="
$map = @{
	m0 = "res://scenes/m0_greybox.tscn"
	m1 = "res://scenes/m1_street.tscn"
	m2 = "res://scenes/l1_party.tscn"
	m3 = "res://scenes/l5_flat.tscn"
}
$scene = $map[$TestScene]
& $godot --path $proj $scene -- --test-scene=$TestScene
$code = $LASTEXITCODE
Write-Host "== EXIT CODE: $code =="
exit $code
