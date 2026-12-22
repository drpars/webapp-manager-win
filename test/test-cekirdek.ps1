<#
  test-cekirdek.ps1 — çekirdek işlevleri geçici bir klasörde dener.
  Gerçek Başlat menüsüne, %LOCALAPPDATA%'ya veya tarayıcılara dokunmaz; tarayıcı başlatmaz.
  Kullanım: pwsh -NoProfile -File test\test-cekirdek.ps1 [-Klasor <geçici klasör>] [-Ag]
  -Ag: siteden simge almayı da dener (github.com'a bağlanır).
#>
param([string]$Klasor = (Join-Path ([IO.Path]::GetTempPath()) 'wuy-test'), [switch]$Ag)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\cekirdek.ps1')
if (Test-Path $Klasor) { Remove-Item $Klasor -Recurse -Force }
Set-WuyKlasor (Join-Path $Klasor 'veri') (Join-Path $Klasor 'kisayol')
$hata = 0
function Assert-Wuy($Kosul, $Ad) { if ($Kosul) { "  TAMAM  $Ad" } else { "  HATA   $Ad"; $script:hata++ } }

"Tarayıcılar:"
$t = Get-WuyTarayici
$t | ForEach-Object { "  $($_.Motor.PadRight(9)) $($_.Ad)  $($_.Exe)" }
Assert-Wuy ($t.Count -ge 1) 'en az bir tarayıcı bulundu'

# Küçük bir PNG üret (48x48) ve simge olarak kullan
Add-Type -AssemblyName PresentationCore
$bmp = [Windows.Media.Imaging.BitmapSource]::Create(48, 48, 96, 96, [Windows.Media.PixelFormats]::Bgra32, $null,
    [byte[]]::new(48 * 48 * 4), 48 * 4)
$enc = [Windows.Media.Imaging.PngBitmapEncoder]::new(); $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
$ms = [IO.MemoryStream]::new(); $enc.Save($ms); $png = $ms.ToArray()

foreach ($tar in ($t | Group-Object Motor | ForEach-Object { $_.Group[0] })) {
    "`n[$($tar.Motor)] $($tar.Ad)"
    $k = New-WuyKayit
    $k.Ad = "Deneme $($tar.Motor)"; $k.Url = 'https://example.com/uygulama?sekme=1'
    $k.TarayiciAd = $tar.Ad; $k.Exe = $tar.Exe
    $k = Save-WuyUygulama $k $png
    $lnk = Join-Path $Klasor "kisayol\$($k.Ad).lnk"
    Assert-Wuy (Test-Path $lnk) 'kısayol oluştu'
    $s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
    "         Arguments: $($s.Arguments)"
    Assert-Wuy ($s.TargetPath -eq $tar.Exe) 'hedef tarayıcı'
    Assert-Wuy ($s.IconLocation -like '*simgeler*.ico,0') 'simge kısayolda'
    $ico = [IO.File]::ReadAllBytes((Get-WuySimgeYolu $k.Id))
    Assert-Wuy ((Test-WuyResim $ico) -eq 'ico') 'simge ICO biçiminde'
    if ($tar.Motor -eq 'gecko') {
        Assert-Wuy (Test-Path (Join-Path (Get-WuyProfilYolu $k.Id) 'chrome\userChrome.css')) 'userChrome.css yazıldı'
        Assert-Wuy ((Get-Content (Join-Path (Get-WuyProfilYolu $k.Id) 'user.js') -Raw) -match 'legacyUserProfileCustomizations') 'user.js yazıldı'
    } else {
        Assert-Wuy ($s.Arguments -match '--app=') 'uygulama penceresi kipi'
    }
    # Yeniden adlandırma ve tam pencere
    $k.Ad = "Yeni ad $($tar.Motor)"; $k.TamPencere = $true
    $k = Save-WuyUygulama $k $null
    Assert-Wuy (-not (Test-Path $lnk)) 'eski kısayol kaldırıldı'
    $lnk2 = Join-Path $Klasor "kisayol\$($k.Ad).lnk"
    Assert-Wuy (Test-Path $lnk2) 'yeni adla kısayol'
    if ($tar.Motor -eq 'chromium') {
        Assert-Wuy ((New-Object -ComObject WScript.Shell).CreateShortcut($lnk2).Arguments -notmatch '--app=') 'tam pencerede --app yok'
    } else {
        Assert-Wuy ((Get-Content (Join-Path (Get-WuyProfilYolu $k.Id) 'chrome\userChrome.css') -Raw) -notmatch 'nav-bar') 'araç çubukları görünür'
    }
    Assert-Wuy (@(Get-WuyUygulama).Count -ge 1) 'kayıt listede'
}

"`nTema ayarı"
Assert-Wuy ((Get-WuyAyar).Tema -eq 'Sistem') 'ayar yokken Sistem'
foreach ($c in @('Açık', 'Klasik Açık'), @('Koyu', 'Klasik Koyu'), @('Tokyo Night', 'Tokyo Night'), @('Bilinmeyen', 'Sistem')) {
    Save-WuyAyar ([pscustomobject]@{ Tema = $c[0] })
    Assert-Wuy ((Get-WuyAyar).Tema -eq $c[1]) "$($c[0]) → $($c[1])"
}

"`nHata denetimleri"
$k = New-WuyKayit; $k.Ad = 'X'; $k.Url = 'ftp://a'; $k.Exe = $t[0].Exe
try { Save-WuyUygulama $k $null | Out-Null; Assert-Wuy $false 'geçersiz adres reddedildi' } catch { Assert-Wuy $true 'geçersiz adres reddedildi' }
$k.Url = 'https://example.com'; $k.Ad = (Get-WuyUygulama)[0].Ad
try { Save-WuyUygulama $k $null | Out-Null; Assert-Wuy $false 'aynı ad reddedildi' } catch { Assert-Wuy $true 'aynı ad reddedildi' }

"`nSilme"
foreach ($u in Get-WuyUygulama) { Remove-WuyUygulama $u -ProfiliSil }
Assert-Wuy (@(Get-WuyUygulama).Count -eq 0) 'liste boş'
Assert-Wuy (@(Get-ChildItem (Join-Path $Klasor 'kisayol')).Count -eq 0) 'kısayollar silindi'
Assert-Wuy (@(Get-ChildItem (Join-Path $Klasor 'veri\profiller')).Count -eq 0) 'profiller silindi'

if ($Ag) {
    "`nSiteden simge (ağ)"
    $b = Get-WuySiteSimgesi 'https://github.com/'
    Assert-Wuy ($b -and (Test-WuyResim $b)) "github simgesi alındı ($((Test-WuyResim $b)), $($b.Length) bayt)"
}

"`nSonuç: $hata hata"
exit $hata
