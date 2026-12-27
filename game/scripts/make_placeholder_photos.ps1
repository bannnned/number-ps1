# РџСЂРѕС†РµРґСѓСЂРЅС‹Рµ В«РїР»РѕС…РёРµ С‚РµР»РµС„РѕРЅРЅС‹Рµ С„РѕС‚РѕВ» вЂ” Р·Р°РіР»СѓС€РєРё РІРјРµСЃС‚Рѕ AI-РіРµРЅРµСЂР°С†РёРё
# (Р±Р°Р»Р°РЅСЃ РіРµРЅРµСЂР°С†РёРё РёР·РѕР±СЂР°Р¶РµРЅРёР№ РЅРµРґРѕСЃС‚СѓРїРµРЅ РІ РЅРѕС‡РЅСѓСЋ СЃРµСЃСЃРёСЋ; Р·Р°РјРµРЅРёС‚СЊ РЅР° AI-РІРµСЂСЃРёРё РїРѕР·Р¶Рµ).
Add-Type -AssemblyName System.Drawing

$dir = Join-Path (Split-Path -Parent $PSScriptRoot) "assets\photos\ai"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$W = 640; $H = 480

function Add-NoiseFlash([System.Drawing.Bitmap]$bmp, [int]$seed, [single]$noise, [int]$fx, [int]$fy, [int]$fr, [single]$flashPow, [int]$vig) {
  $rect = New-Object System.Drawing.Rectangle(0, 0, $W, $H)
  $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $len = $W * $H * 4
  $bytes = New-Object byte[] $len
  [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $len)
  $rand = New-Object System.Random($seed)
  for ($p = 0; $p -lt ($len / 4); $p++) {
    $i = $p * 4
    $x = $p % $W; $y = [int][Math]::Floor($p / $W)
    $n = $rand.NextDouble() * 2.0 - 1.0
    $add = [int]($n * $noise)
    # РІСЃРїС‹С€РєР°: СЂР°РґРёР°Р»СЊРЅРѕРµ РѕСЃРІРµС‚Р»РµРЅРёРµ РѕС‚ (fx,fy)
    $d = [Math]::Sqrt([Math]::Pow($x - $fx, 2) + [Math]::Pow($y - $fy, 2))
    $f = [Math]::Pow([Math]::Max(0.0, 1.0 - $d / $fr), 2.0) * $flashPow
    # РІРёРЅСЊРµС‚РєР°: Р·Р°С‚РµРјРЅРµРЅРёРµ РєСЂР°С‘РІ
    $dx = [Math]::Abs($x - $W / 2) / ($W / 2); $dy = [Math]::Abs($y - $H / 2) / ($H / 2)
    $vd = [Math]::Pow([Math]::Min(1.0, [Math]::Sqrt($dx * $dx + $dy * $dy) * 0.85), 2.2) * $vig
    for ($c = 0; $c -lt 3; $c++) {
      $v = $bytes[$i + $c] + $add + $f * (255 - $bytes[$i + $c]) - $vd * $bytes[$i + $c]
      if ($v -gt 255) { $v = 255 } elseif ($v -lt 0) { $v = 0 }
      $bytes[$i + $c] = [byte]$v
    }
  }
  [System.Runtime.InteropServices.Marshal]::Copy($bytes, 0, $data.Scan0, $len)
  $bmp.UnlockBits($data)
}

function Save([System.Drawing.Bitmap]$bmp, [string]$name) {
  $bmp.Save((Join-Path $dir $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  Write-Host "OK $name"
}

# --- p01: РјРµСЃРёРІРѕ РЅР° Р»РёРЅРѕР»РµСѓРјРµ -------------------------------------------
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 92, 74, 62))
# РїСЏС‚РЅР° Р»РёРЅРѕР»РµСѓРјР°
$r = New-Object System.Random(7)
for ($k = 0; $k -lt 90; $k++) {
  $x = $r.Next($W); $y = $r.Next($H); $s = $r.Next(8, 60)
  $col = [System.Drawing.Color]::FromArgb(120, 70 + $r.Next(30), 55 + $r.Next(20), 45 + $r.Next(20))
  $br = New-Object System.Drawing.SolidBrush($col)
  $g.FillEllipse($br, $x, $y, $s, $s * 0.6)
  $br.Dispose()
}
# РјРѕРєСЂРѕРµ С‚С‘РјРЅРѕРµ РїСЏС‚РЅРѕ
$dark = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(230, 18, 14, 12))
$g.FillEllipse($dark, 180, 240, 260, 150)
$g.FillEllipse($dark, 300, 220, 180, 120)
# СЂРѕР·РѕРІР°С‚Рѕ-СЃРµСЂС‹Р№ РїРѕР»РёСЌС‚РёР»РµРЅ: СЃР»СѓС‡Р°Р№РЅС‹Рµ Р±Р»РµРґРЅС‹Рµ С‚СЂРµСѓРіРѕР»СЊРЅРёРєРё
$r2 = New-Object System.Random(13)
for ($k = 0; $k -lt 26; $k++) {
  $cx = 200 + $r2.Next(260); $cy = 230 + $r2.Next(160)
  $pts = @([System.Drawing.PointF]::new($cx, $cy), [System.Drawing.PointF]::new($cx + $r2.Next(-70, 70), $cy + $r2.Next(-50, 50)), [System.Drawing.PointF]::new($cx + $r2.Next(-60, 60), $cy + $r2.Next(-40, 40)))
  $shade = 150 + $r2.Next(70)
  $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(200, $shade, ($shade - 25), ($shade - 40)))
  $g.FillPolygon($br, $pts)
  $br.Dispose()
}
$g.Dispose()
Add-NoiseFlash $bmp 3 26 210 200 700 0.55 0.5
Save $bmp "p01.png"

# --- p09: РЅРѕС‡РЅРѕР№ Р»РµСЃ, РїСѓСЃС‚Рѕ ----------------------------------------------
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 14, 16, 12))
$r3 = New-Object System.Random(21)
# СЃС‚РІРѕР»С‹: С‚С‘РјРЅС‹Рµ РІРµСЂС‚РёРєР°Р»СЊРЅС‹Рµ РїРѕР»РѕСЃС‹ СЃРѕ СЃР»СѓС‡Р°Р№РЅС‹Рј РЅР°РєР»РѕРЅРѕРј
for ($k = 0; $k -lt 9; $k++) {
  $x0 = 40 + $r3.Next(560); $tw = 8 + $r3.Next(22); $tilt = $r3.Next(-30, 30)
  $shade = 20 + $r3.Next(26)
  $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, $shade, ($shade + 2), $shade))
  $pts = @([System.Drawing.PointF]::new($x0, $H), [System.Drawing.PointF]::new($x0 + $tilt, 0), [System.Drawing.PointF]::new($x0 + $tilt + $tw, 0), [System.Drawing.PointF]::new($x0 + $tw, $H))
  $g.FillPolygon($br, $pts)
  $br.Dispose()
}
# Р·РµРјР»СЏ: С‡СѓС‚СЊ СЃРІРµС‚Р»РµРµ РІРЅРёР·Сѓ
$ground = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 30, 28, 22))
$g.FillRectangle($ground, 0, 360, $W, 120)
$g.Dispose()
Add-NoiseFlash $bmp 5 26 300 270 300 0.42 0.5
Save $bmp "p09.png"

# --- p10: РЅРѕС‡РЅРѕР№ Р»РµСЃ, С‚РµР»Рѕ -----------------------------------------------
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 13, 15, 11))
$r4 = New-Object System.Random(21)
for ($k = 0; $k -lt 9; $k++) {
  $x0 = 40 + $r4.Next(560); $tw = 8 + $r4.Next(22); $tilt = $r4.Next(-30, 30)
  $shade = 18 + $r4.Next(24)
  $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, $shade, ($shade + 2), $shade))
  $pts = @([System.Drawing.PointF]::new($x0, $H), [System.Drawing.PointF]::new($x0 + $tilt, 0), [System.Drawing.PointF]::new($x0 + $tilt + $tw, 0), [System.Drawing.PointF]::new($x0 + $tw, $H))
  $g.FillPolygon($br, $pts)
  $br.Dispose()
}
$ground = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 28, 26, 20))
$g.FillRectangle($ground, 0, 360, $W, 120)
# РЅРµРїРѕРґРІРёР¶РЅРѕРµ С‚РµР»Рѕ: С‚С‘РјРЅС‹Р№ РІС‹С‚СЏРЅСѓС‚С‹Р№ СЃРёР»СѓСЌС‚ РІРґР°Р»РµРєРµ
$body = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 10, 9, 8))
$g.FillEllipse($body, 470, 330, 70, 26)
$g.FillRectangle($body, 500, 320, 34, 22)
$g.Dispose()
Add-NoiseFlash $bmp 5 26 300 270 300 0.42 0.5
Save $bmp "p10.png"

# --- p02: надпись на стене туалета ---------------------------------------
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 122, 118, 106))
$r5 = New-Object System.Random(33)
for ($k = 0; $k -lt 50; $k++) {
  $x = $r5.Next($W); $y = $r5.Next($H); $s = $r5.Next(6, 50)
  $shade = 105 + $r5.Next(40)
  $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(150, $shade, $shade, ($shade - 8)))
  $g.FillEllipse($br, $x, $y, $s, $s * 0.7)
  $br.Dispose()
}
$font = New-Object System.Drawing.Font("Arial", 40, [System.Drawing.FontStyle]::Bold)
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 28, 28, 30))
$g.DrawString("НАПИШИ, ЕСЛИ ТЫ", $font, $brush, 90, 160)
$g.DrawString("ДОЛБОЁБ@____", $font, $brush, 90, 225)
$g.Dispose()
Add-NoiseFlash $bmp 9 22 320 240 520 0.5 0.45
Save $bmp "p02.png"

# --- p03: промзона --------------------------------------------------------
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 150, 152, 155))
# небо: верхняя треть
$sky = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 138, 145, 152))
$g.FillRectangle($sky, 0, 0, $W, 150)
# кирпичная стена
$brick = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 112, 66, 52))
$g.FillRectangle($brick, 0, 150, $W, 210)
$r6 = New-Object System.Random(77)
for ($row = 0; $row -lt 9; $row++) {
  $yy = 150 + $row * 23
  for ($col = 0; $col -lt 18; $col++) {
    $xx = $col * 40 + ($row % 2) * 20
    $shade = 100 + $r6.Next(26)
    $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, $shade + 10, $shade - 40, $shade - 52))
    $g.FillRectangle($br, $xx + 2, $yy + 2, 36, 19)
    $br.Dispose()
  }
}
# кусок забора: вертикальные прутья справа
$fence = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 60, 62, 66))
for ($k = 0; $k -lt 12; $k++) { $g.FillRectangle($fence, 480 + $k * 14, 140, 4, 220) }
$g.Dispose()
Add-NoiseFlash $bmp 11 24 260 200 620 0.5 0.5
Save $bmp "p03.png"

# --- inscription: надпись на стене туалета (текстура для мира) -----------
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 108, 104, 94))
$r5 = New-Object System.Random(33)
for ($k = 0; $k -lt 50; $k++) {
  $x = $r5.Next($W); $y = $r5.Next($H); $s = $r5.Next(6, 50)
  $shade = 92 + $r5.Next(40)
  $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(150, $shade, $shade, ($shade - 8)))
  $g.FillEllipse($br, $x, $y, $s, $s * 0.7)
  $br.Dispose()
}
$font = New-Object System.Drawing.Font("Arial", 42, [System.Drawing.FontStyle]::Bold)
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 24, 24, 26))
$g.DrawString("НАПИШИ, ЕСЛИ ТЫ", $font, $brush, 60, 100)
$g.DrawString("ДОЛБОЁБ@", $font, $brush, 60, 175)
$g.DrawString("8-926-13__", $font, $brush, 60, 250)
$g.Dispose()
Add-NoiseFlash $bmp 9 14 320 200 620 0.35 0.4
Save $bmp "inscription.png"

Write-Host "DONE"


