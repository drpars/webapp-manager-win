<#
  olustur-simge.ps1 — Web Uygulaması Yöneticisi'nin simgesini vektörden çizer.
  Çıktı: ../simge.ico (16–256 px, PNG gömülü kareler) ve bir önizleme PNG'si (varsayılan: geçici klasör)
  Yalnızca bu iki dosyayı yazar. Dışarıdan bir şey indirmez.
  Kullanım: pwsh -NoProfile -File araclar\olustur-simge.ps1 [-Onizleme <png>]
#>
param([string]$Onizleme = (Join-Path ([IO.Path]::GetTempPath()) 'wuy-simge-onizleme.png'))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore, WindowsBase
$kok = Split-Path $PSScriptRoot -Parent
$icoYolu = Join-Path $kok 'simge.ico'
$onizleme = $Onizleme
New-Item -ItemType Directory -Force (Split-Path $onizleme) | Out-Null

function New-Renk([string]$Hex, [byte]$Alfa = 255) {
    $r = [Windows.Media.ColorConverter]::ConvertFromString($Hex); $r.A = $Alfa; $r
}
function New-Firca([string]$Hex, [byte]$Alfa = 255) { [Windows.Media.SolidColorBrush]::new((New-Renk $Hex $Alfa)) }

$gradyan = [Windows.Media.LinearGradientBrush]::new((New-Renk '#2563EB'), (New-Renk '#7C3AED'), [Windows.Point]::new(0, 0), [Windows.Point]::new(1, 1))
$beyaz = [Windows.Media.Brushes]::White

# 256 birimlik tuval üzerinde çizer; $Boyut piksele ölçeklenir.
function New-WuySimgeKaresi([int]$Boyut) {
    $g = [Windows.Media.DrawingVisual]::new()
    $dc = $g.RenderOpen()
    $o = $Boyut / 256.0
    $dc.PushTransform([Windows.Media.ScaleTransform]::new($o, $o))
    $kucuk = $Boyut -le 24

    # Zemin: yuvarlatılmış kare, mavi → mor
    $dc.DrawRoundedRectangle($gradyan, $null, [Windows.Rect]::new(8, 8, 240, 240), 56, 56)
    # Hafif parlaklık (üst yarı)
    $parlak = [Windows.Media.LinearGradientBrush]::new((New-Renk '#FFFFFF' 40), (New-Renk '#FFFFFF' 0), 90)
    $dc.DrawRoundedRectangle($parlak, $null, [Windows.Rect]::new(8, 8, 240, 120), 56, 56)

    # Tarayıcı penceresi
    $golge = New-Firca '#1E1B4B' 70
    $dc.DrawRoundedRectangle($golge, $null, [Windows.Rect]::new(40, 62, 176, 150), 22, 22)
    $dc.DrawRoundedRectangle($beyaz, $null, [Windows.Rect]::new(40, 54, 176, 150), 22, 22)
    if (-not $kucuk) {
        foreach ($x in 64, 86, 108) { $dc.DrawEllipse((New-Firca '#7C3AED' 110), $null, [Windows.Point]::new($x, 78), 7, 7) }
        $dc.DrawRectangle((New-Firca '#E5E7EB'), $null, [Windows.Rect]::new(40, 98, 176, 3))
    }

    # Uygulama kutucukları: üç dolu, biri "+"
    if ($kucuk) { $ust = 72; $kenar = 52; $ara = 12 } else { $ust = 117; $kenar = 34; $ara = 10 }
    $sol = 128 - $kenar - $ara / 2
    $sag = $sol + $kenar + $ara; $alt = $ust + $kenar + $ara
    $konum = @(@($sol, $ust), @($sag, $ust), @($sol, $alt), @($sag, $alt))
    for ($i = 0; $i -lt 3; $i++) {
        $dc.DrawRoundedRectangle($gradyan, $null, [Windows.Rect]::new($konum[$i][0], $konum[$i][1], $kenar, $kenar), 10, 10)
    }
    $px = $konum[3][0] + $kenar / 2; $py = $konum[3][1] + $kenar / 2
    $kalem = [Windows.Media.Pen]::new($gradyan, ($kucuk ? 12 : 9)); $kalem.StartLineCap = 'Round'; $kalem.EndLineCap = 'Round'
    $kol = $kenar * 0.32
    $dc.DrawLine($kalem, [Windows.Point]::new($px - $kol, $py), [Windows.Point]::new($px + $kol, $py))
    $dc.DrawLine($kalem, [Windows.Point]::new($px, $py - $kol), [Windows.Point]::new($px, $py + $kol))

    $dc.Pop(); $dc.Close()
    $rtb = [Windows.Media.Imaging.RenderTargetBitmap]::new($Boyut, $Boyut, 96, 96, 'Pbgra32')
    $rtb.Render($g)
    $enc = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $ms = [IO.MemoryStream]::new(); $enc.Save($ms); $ms.ToArray()
}

$boyutlar = 16, 20, 24, 32, 40, 48, 64, 128, 256
$kareler = foreach ($b in $boyutlar) { , (New-WuySimgeKaresi $b) }

# Çok kareli ICO
$ms = [IO.MemoryStream]::new(); $bw = [IO.BinaryWriter]::new($ms)
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$boyutlar.Count)
$konum = 6 + 16 * $boyutlar.Count
for ($i = 0; $i -lt $boyutlar.Count; $i++) {
    $b = $boyutlar[$i] -ge 256 ? 0 : $boyutlar[$i]
    $bw.Write([byte]$b); $bw.Write([byte]$b); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$kareler[$i].Length); $bw.Write([uint32]$konum)
    $konum += $kareler[$i].Length
}
foreach ($k in $kareler) { $bw.Write([byte[]]$k) }
$bw.Flush(); [IO.File]::WriteAllBytes($icoYolu, $ms.ToArray())

# Önizleme: açık ve koyu zemin üzerinde 256, 64, 32, 16
$g = [Windows.Media.DrawingVisual]::new(); $dc = $g.RenderOpen()
$dc.DrawRectangle((New-Firca '#F3F3F3'), $null, [Windows.Rect]::new(0, 0, 720, 300))
$dc.DrawRectangle((New-Firca '#202020'), $null, [Windows.Rect]::new(360, 0, 360, 300))
foreach ($zx in 0, 360) {
    $x = $zx + 20
    foreach ($b in 256, 32, 16) {
        $i = [Array]::IndexOf($boyutlar, $b)
        $res = [Windows.Media.Imaging.BitmapFrame]::Create([IO.MemoryStream]::new($kareler[$i]))
        $y = $b -eq 256 ? 22 : 130
        if ($b -ne 256) { $x += 8 }
        $dc.DrawImage($res, [Windows.Rect]::new($x, $y, $b, $b))
        $x += $b
    }
}
$dc.Close()
$rtb = [Windows.Media.Imaging.RenderTargetBitmap]::new(720, 300, 96, 96, 'Pbgra32'); $rtb.Render($g)
$enc = [Windows.Media.Imaging.PngBitmapEncoder]::new(); $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
$f = [IO.File]::Create($onizleme); $enc.Save($f); $f.Close()
"Simge: $icoYolu ($((Get-Item $icoYolu).Length) bayt)"
"Önizleme: $onizleme"
