<#
  cekirdek.ps1 — Web Uygulaması Yöneticisi'nin arayüzsüz işlevleri

  Arayüz (WebUygulamaYoneticisi.ps1) ve test betiği bu dosyayı dot-source eder.
  Kendi başına bir şey yapmaz; işlevler çağrıldığında şunlara yazar:
    Veri klasörü     : %LOCALAPPDATA%\WebUygulamaYoneticisi  (uygulamalar.json, ayarlar.json, profiller\, simgeler\)
    Kısayol klasörü  : Başlat menüsü\Programlar\Web Uygulamaları
  Testte ikisi de Set-WuyKlasor ile geçici bir klasöre yönlendirilir.

  Tarayıcı türleri:
    chromium (Edge, Chrome, Brave, Vivaldi…): --user-data-dir ile ayrı profil, --app ile adres çubuksuz pencere.
    gecko    (Firefox, Zen, LibreWolf…)     : -profile ile ayrı profil, userChrome.css ile araç çubukları gizlenir.

  Pencere türleri (kayıttaki Pencere alanı):
    sayfa    yalnızca site
    dugmeli  Firefox'un kendi web uygulaması penceresi (-taskbar-tab): geri, yenile, uzantılar tek satırda.
             Firefox bunu dışarıdan kullanım için belgelemiyor; yalnızca Firefox'ta açılır (162 ile denendi).
    tam      adres çubuğu ve eklenti düğmeleri görünen tarayıcı penceresi
#>

$script:WuySurum   = '0.1.0'
$script:WuyAumid   = 'drpars.WebUygulamaYoneticisi'
$script:WuyVeri    = Join-Path $env:LOCALAPPDATA 'WebUygulamaYoneticisi'
$script:WuyKisayol = Join-Path ([Environment]::GetFolderPath('Programs')) 'Web Uygulamaları'
$script:Utf8       = [Text.UTF8Encoding]::new($false)

function Set-WuyKlasor([string]$Veri, [string]$Kisayol) {
    if ($Veri)    { $script:WuyVeri = $Veri }
    if ($Kisayol) { $script:WuyKisayol = $Kisayol }
}

function Get-WuyProfilYolu([string]$Id) { Join-Path $script:WuyVeri "profiller\$Id" }
function Get-WuySimgeYolu([string]$Id)  { Join-Path $script:WuyVeri "simgeler\$Id.ico" }

# ---------------------------------------------------------------- Tarayıcılar

function Get-WuyMotor([string]$Exe) {
    switch -Regex ([IO.Path]::GetFileNameWithoutExtension($Exe).ToLowerInvariant()) {
        '^(msedge|chrome|brave|vivaldi|chromium|thorium)$' { 'chromium' }
        '^(firefox|zen|librewolf|waterfox|floorp)$'       { 'gecko' }
        default { $null }
    }
}

function Get-WuyTarayici {
    $bulunan = [ordered]@{}
    $ekle = {
        param($Ad, $Exe)
        if (-not $Exe -or -not (Test-Path -LiteralPath $Exe)) { return }
        $motor = Get-WuyMotor $Exe
        $anahtar = $Exe.ToLowerInvariant()
        if (-not $motor -or $bulunan.Contains($anahtar)) { return }
        $bulunan[$anahtar] = [pscustomobject]@{ Ad = $Ad; Exe = $Exe; Motor = $motor }
    }
    $kokler = 'HKCU:\SOFTWARE\Clients\StartMenuInternet',
              'HKLM:\SOFTWARE\Clients\StartMenuInternet',
              'HKLM:\SOFTWARE\WOW6432Node\Clients\StartMenuInternet'
    foreach ($kok in $kokler) {
        if (-not (Test-Path $kok)) { continue }
        foreach ($a in Get-ChildItem $kok) {
            $komut = (Get-ItemProperty -LiteralPath "$($a.PSPath)\shell\open\command" -ErrorAction SilentlyContinue).'(default)'
            if (-not $komut) { continue }
            $exe = if ($komut -match '^\s*"([^"]+)"') { $Matches[1] } else { ($komut.Trim() -split '\s+')[0] }
            $ad = (Get-ItemProperty -LiteralPath $a.PSPath -ErrorAction SilentlyContinue).'(default)'
            if (-not $ad) { $ad = $a.PSChildName }
            & $ekle $ad $exe
        }
    }
    $scoop = Join-Path $HOME 'scoop\apps'
    $scoopYollari = [ordered]@{
        'Zen (scoop)'       = 'zen-browser\current\zen.exe'
        'LibreWolf (scoop)' = 'librewolf\current\librewolf.exe'
        'Firefox (scoop)'   = 'firefox\current\firefox.exe'
        'Brave (scoop)'     = 'brave\current\brave.exe'
        'Vivaldi (scoop)'   = 'vivaldi\current\Application\vivaldi.exe'
        'Chromium (scoop)'  = 'chromium\current\chrome.exe'
    }
    foreach ($k in $scoopYollari.Keys) { & $ekle $k (Join-Path $scoop $scoopYollari[$k]) }
    @($bulunan.Values)
}

# ---------------------------------------------------------------- Kayıtlar

function Read-WuyJson([string]$Dosya, $Varsayilan) {
    if (Test-Path -LiteralPath $Dosya) {
        $m = Get-Content -LiteralPath $Dosya -Raw -Encoding utf8
        if ($m.Trim()) { return ($m | ConvertFrom-Json) }
    }
    $Varsayilan
}

function Write-WuyJson([string]$Dosya, $Nesne) {
    New-Item -ItemType Directory -Force (Split-Path $Dosya) | Out-Null
    [IO.File]::WriteAllText($Dosya, ($Nesne | ConvertTo-Json -Depth 5), $script:Utf8)
}

# 0.1.0 kayıtlarındaki TamPencere (doğru/yanlış) alanını Pencere türüne çevirir.
function Get-WuyUygulama {
    $liste = Read-WuyJson (Join-Path $script:WuyVeri 'uygulamalar.json') @()
    @($liste | Where-Object { $_ } | ForEach-Object {
        if (-not $_.Pencere) {
            $_ | Add-Member -NotePropertyName Pencere -NotePropertyValue ($_.TamPencere ? 'tam' : 'sayfa') -Force
            $_.psobject.Properties.Remove('TamPencere')
        }
        if ($null -eq $_.SekmeId) { $_ | Add-Member -NotePropertyName SekmeId -NotePropertyValue '' -Force }
        $_
    })
}

function Test-WuyDugmeli([string]$Exe) { [IO.Path]::GetFileNameWithoutExtension($Exe) -eq 'firefox' }

function Save-WuyUygulamaListesi($Liste) {
    Write-WuyJson (Join-Path $script:WuyVeri 'uygulamalar.json') @($Liste)
}

$script:WuyTemalar = 'Sistem', 'Klasik Açık', 'Klasik Koyu', 'Tokyo Night', 'Tokyo Night Açık'

# 0.1.0'ın "Açık" ve "Koyu" adlarını yenilerine çevirir; tanınmayan ad Sistem olur.
function Get-WuyTemaAdi([string]$Ad) {
    switch ($Ad) {
        'Açık'  { 'Klasik Açık' }
        'Koyu'  { 'Klasik Koyu' }
        default { if ($Ad -in $script:WuyTemalar) { $Ad } else { 'Sistem' } }
    }
}

function Get-WuyAyar {
    $a = Read-WuyJson (Join-Path $script:WuyVeri 'ayarlar.json') $null
    if (-not $a) { $a = [pscustomobject]@{ Tema = 'Sistem' } }
    $a | Add-Member -NotePropertyName Tema -NotePropertyValue (Get-WuyTemaAdi $a.Tema) -Force
    $a
}

function Save-WuyAyar($Ayar) { Write-WuyJson (Join-Path $script:WuyVeri 'ayarlar.json') $Ayar }

# ---------------------------------------------------------------- Simgeler

function Test-WuyResim([byte[]]$B) {
    if (-not $B -or $B.Length -lt 24) { return $null }
    if ($B[0] -eq 0x89 -and $B[1] -eq 0x50 -and $B[2] -eq 0x4E -and $B[3] -eq 0x47) { return 'png' }
    if ($B[0] -eq 0 -and $B[1] -eq 0 -and $B[2] -eq 1 -and $B[3] -eq 0) { return 'ico' }
    if ($B[0] -eq 0xFF -and $B[1] -eq 0xD8) { return 'jpg' }
    $null
}

# PNG/JPG/ICO baytlarını .ico dosyasına yazar. ICO olduğu gibi kalır; diğerleri en fazla 256 px PNG'ye
# küçültülür ve PNG gömülü tek görüntülü bir ICO'ya sarılır (Windows Vista sonrası bunu okur).
function Save-WuySimge([byte[]]$Bayt, [string]$Hedef) {
    $tur = Test-WuyResim $Bayt
    if (-not $tur) { throw 'Desteklenmeyen resim biçimi (PNG, JPG veya ICO olmalı).' }
    New-Item -ItemType Directory -Force (Split-Path $Hedef) | Out-Null
    if ($tur -eq 'ico') { [IO.File]::WriteAllBytes($Hedef, $Bayt); return }

    Add-Type -AssemblyName PresentationCore
    $giris = [IO.MemoryStream]::new($Bayt)
    $kaynak = [Windows.Media.Imaging.BitmapFrame]::Create($giris, 'None', 'OnLoad')
    $boyut = [Math]::Min(256, [Math]::Max($kaynak.PixelWidth, $kaynak.PixelHeight))
    $olcek = $boyut / [Math]::Max($kaynak.PixelWidth, $kaynak.PixelHeight)
    $resim = if ($olcek -lt 1) {
        [Windows.Media.Imaging.TransformedBitmap]::new($kaynak, [Windows.Media.ScaleTransform]::new($olcek, $olcek))
    } else { $kaynak }
    $kodlayici = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $kodlayici.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($resim))
    $png = [IO.MemoryStream]::new(); $kodlayici.Save($png); $pngBayt = $png.ToArray()

    $g = $resim.PixelWidth; $y = $resim.PixelHeight
    $ms = [IO.MemoryStream]::new(); $bw = [IO.BinaryWriter]::new($ms)
    $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]1)
    $bw.Write([byte]($g -ge 256 ? 0 : $g)); $bw.Write([byte]($y -ge 256 ? 0 : $y))
    $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([uint16]1); $bw.Write([uint16]32)
    $bw.Write([uint32]$pngBayt.Length); $bw.Write([uint32]22); $bw.Write($pngBayt); $bw.Flush()
    [IO.File]::WriteAllBytes($Hedef, $ms.ToArray())
}

# Simgeyi yalnızca sitenin kendisinden ister (üçüncü taraf favicon servisi kullanılmaz).
function Get-WuySiteSimgesi([string]$Url) {
    $u = [Uri]$Url
    $kok = "$($u.Scheme)://$($u.Authority)"
    $adaylar = [Collections.Generic.List[string]]::new()
    try {
        $sayfa = Invoke-WebRequest -Uri $Url -TimeoutSec 10 -MaximumRedirection 5 -ErrorAction Stop
        $etiketler = [regex]::Matches($sayfa.Content, '<link\b[^>]*>', 'IgnoreCase')
        $siralı = foreach ($e in $etiketler) {
            $t = $e.Value
            if ($t -notmatch 'rel\s*=\s*["'']?([^"''>]*icon[^"''>]*)') { continue }
            $rel = $Matches[1].ToLowerInvariant()
            if ($t -notmatch 'href\s*=\s*["'']([^"'']+)') { continue }
            $href = [Net.WebUtility]::HtmlDecode($Matches[1])
            if ($href -match '\.svg(\?|$)' -or $t -match 'image/svg') { continue }
            $puan = 0
            if ($rel -match 'apple-touch-icon') { $puan += 300 }
            if ($t -match 'sizes\s*=\s*["'']?(\d+)') { $puan += [int]$Matches[1] }
            [pscustomobject]@{ Puan = $puan; Adres = [Uri]::new($u, $href).AbsoluteUri }
        }
        foreach ($s in ($siralı | Sort-Object Puan -Descending)) { $adaylar.Add($s.Adres) }
    } catch { }
    $adaylar.Add("$kok/apple-touch-icon.png")
    $adaylar.Add("$kok/favicon.ico")
    foreach ($a in $adaylar) {
        try {
            $y = Invoke-WebRequest -Uri $a -TimeoutSec 10 -MaximumRedirection 5 -ErrorAction Stop
            $b = [byte[]]$y.RawContentStream.ToArray()
            if ($b.Length -le 2MB -and (Test-WuyResim $b)) { return , $b }
        } catch { }
    }
    $null
}

# ---------------------------------------------------------------- Profil ve kısayol

function Get-WuyArguman($U, [switch]$TamPencere) {
    $profil = Get-WuyProfilYolu $U.Id
    if ($U.Motor -eq 'chromium') {
        $ortak = "--user-data-dir=`"$profil`" --no-first-run --no-default-browser-check"
        if ($U.Pencere -eq 'tam' -or $TamPencere) { "$ortak `"$($U.Url)`"" } else { "$ortak --app=`"$($U.Url)`"" }
    } elseif ($U.Pencere -eq 'dugmeli') {
        "-taskbar-tab $($U.SekmeId) -new-window `"$($U.Url)`" -profile `"$profil`" -container 0"
    } else {
        "-profile `"$profil`" -new-window `"$($U.Url)`""
    }
}

function Initialize-WuyGeckoProfil($U) {
    $profil = Get-WuyProfilYolu $U.Id
    New-Item -ItemType Directory -Force (Join-Path $profil 'chrome') | Out-Null
    $dugmeli = $U.Pencere -eq 'dugmeli'
    # user.js değerleri profile kalıcı işlenir; tür değişince eskisi kalmasın diye türe bağlı olanlar her seferinde yazılır.
    # blankWindow: Firefox açılışta önce boş bir pencere gösterir; düğmeli pencerede onu kullanamayıp kapatıyor (aç-kapan).
    $tercihler = @(
        '// Web Uygulamasi Yoneticisi tarafindan yazilir; her duzenlemede yeniden olusur.'
        'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
        "user_pref(`"browser.tabs.inTitlebar`", $($dugmeli ? 1 : 0));"
        "user_pref(`"browser.taskbarTabs.enabled`", $($dugmeli ? 'true' : 'false'));"
        "user_pref(`"browser.startup.blankWindow`", $($dugmeli ? 'false' : 'true'));"
        'user_pref("browser.shell.checkDefaultBrowser", false);'
        'user_pref("browser.aboutwelcome.enabled", false);'
        'user_pref("browser.startup.homepage_override.mstone", "ignore");'
        'user_pref("datareporting.policy.dataSubmissionPolicyBypassNotification", true);'
        'user_pref("browser.tabs.warnOnClose", false);'
        'user_pref("browser.translations.automaticallyPopup", false);'
        'user_pref("media.videocontrols.picture-in-picture.video-toggle.enabled", false);'
        'user_pref("browser.toolbars.bookmarks.visibility", "never");'
    )
    [IO.File]::WriteAllLines((Join-Path $profil 'user.js'), $tercihler, $script:Utf8)
    if ($dugmeli) { Write-WuySekmeKaydi $U $profil }
    $css = if ($dugmeli) {
        '/* Firefox kendi web uygulaması penceresini çizer. */'
    } elseif ($U.Pencere -eq 'tam') {
        '#TabsToolbar { visibility: collapse !important; }'
    } else {
        '#navigator-toolbox, #TabsToolbar, #nav-bar, #PersonalToolbar { visibility: collapse !important; }'
    }
    [IO.File]::WriteAllText((Join-Path $profil 'chrome\userChrome.css'),
        "/* Web Uygulamasi Yoneticisi */`n$css`n", $script:Utf8)
}

# Firefox'un web uygulaması kaydı. Profildeki başka kayıtlar korunur.
function Write-WuySekmeKaydi($U, [string]$Profil) {
    $dosya = Join-Path $Profil 'taskbartabs\taskbartabs.json'
    $var = Read-WuyJson $dosya $null
    $digerleri = @($var.taskbarTabs | Where-Object { $_ -and $_.id -ne $U.SekmeId })
    Write-WuyJson $dosya ([ordered]@{
        version     = 1
        taskbarTabs = @($digerleri) + [ordered]@{
            id = $U.SekmeId; scopes = @(@{ hostname = ([Uri]$U.Url).Host; prefix = '/' })
            userContextId = 0; startUrl = $U.Url; name = $U.Ad
        }
    })
    # Pencere ve görev çubuğu simgesi buradan okunur; yoksa Firefox genel bir küre gösterir.
    $simge = Get-WuySimgeYolu $U.Id
    $hedef = Join-Path $Profil "taskbartabs\icons\$($U.SekmeId).ico"
    if (Test-Path -LiteralPath $simge) {
        New-Item -ItemType Directory -Force (Split-Path $hedef) | Out-Null
        Copy-Item -LiteralPath $simge -Destination $hedef -Force
    } elseif (Test-Path -LiteralPath $hedef) { Remove-Item -LiteralPath $hedef -Force }
}

function Get-WuyGecerliAd([string]$Ad) {
    $temiz = ($Ad.ToCharArray() | Where-Object { [IO.Path]::GetInvalidFileNameChars() -notcontains $_ }) -join ''
    $temiz = $temiz.Trim().TrimEnd('.')
    if (-not $temiz) { throw 'Ad geçerli bir dosya adı olmalı.' }
    $temiz
}

function Get-WuyKisayolYollari($U) {
    $ad = Get-WuyGecerliAd $U.Ad
    $y = @(Join-Path $script:WuyKisayol "$ad.lnk")
    if ($U.Masaustu) { $y += Join-Path ([Environment]::GetFolderPath('Desktop')) "$ad.lnk" }
    $y
}

function Write-WuyKisayol($U, [string]$Yol) {
    New-Item -ItemType Directory -Force (Split-Path $Yol) | Out-Null
    $kabuk = New-Object -ComObject WScript.Shell
    $k = $kabuk.CreateShortcut($Yol)
    $k.TargetPath = $U.Exe
    $k.Arguments = Get-WuyArguman $U
    $k.WorkingDirectory = Split-Path $U.Exe
    $simge = Get-WuySimgeYolu $U.Id
    $k.IconLocation = if (Test-Path -LiteralPath $simge) { "$simge,0" } else { "$($U.Exe),0" }
    $k.Description = "Web uygulaması: $($U.Url) ($($U.TarayiciAd))"
    $k.Save()
    # Pencere bu kimliği taşır; kısayolda da olunca görev çubuğunda aynı düğmede toplanırlar.
    if ($U.Pencere -eq 'dugmeli') {
        try { Initialize-WuyYerel; [Wuy.Yerel]::KisayolKimligi($Yol, $U.SekmeId) } catch { }
    }
}

function Remove-WuyKisayol($U) {
    foreach ($y in (Get-WuyKisayolYollari $U)) {
        if (Test-Path -LiteralPath $y) { Remove-Item -LiteralPath $y -Force }
    }
}

function Test-WuyUrl([string]$Url) {
    $u = $null
    [Uri]::TryCreate($Url, 'Absolute', [ref]$u) -and $u.Scheme -in 'http', 'https'
}

# Yeni kayıt ($U.Id boş) ya da var olanı günceller. $SimgeBayt verilirse simge değişir.
function Save-WuyUygulama($U, [byte[]]$SimgeBayt) {
    if (-not $U.Ad -or -not $U.Ad.Trim()) { throw 'Ad boş olamaz.' }
    if (-not (Test-WuyUrl $U.Url)) { throw 'Adres http:// veya https:// ile başlayan tam bir adres olmalı.' }
    if (-not $U.Exe -or -not (Test-Path -LiteralPath $U.Exe)) { throw 'Seçilen tarayıcı bulunamadı.' }
    $U.Ad = $U.Ad.Trim()
    $U.Motor = Get-WuyMotor $U.Exe
    if ($U.Pencere -notin 'sayfa', 'dugmeli', 'tam') { throw 'Geçersiz pencere türü.' }
    if ($U.Pencere -eq 'dugmeli') {
        if (-not (Test-WuyDugmeli $U.Exe)) { throw 'Düğmeli pencere yalnızca Firefox ile kullanılabilir.' }
        if (-not $U.SekmeId) { $U.SekmeId = [guid]::NewGuid().ToString() }
    }
    $liste = [Collections.Generic.List[object]]::new()
    foreach ($x in Get-WuyUygulama) { $liste.Add($x) }

    $cakisan = $liste | Where-Object { $_.Id -ne $U.Id -and (Get-WuyGecerliAd $_.Ad) -eq (Get-WuyGecerliAd $U.Ad) }
    if ($cakisan) { throw "'$($U.Ad)' adında başka bir uygulama var." }

    if ($U.Id) {
        $eski = $liste | Where-Object Id -eq $U.Id | Select-Object -First 1
        if ($eski) {
            if ($eski.Motor -ne $U.Motor) { throw 'Kurulu bir uygulamanın tarayıcı türü değiştirilemez (Chromium ↔ Firefox). Yeni uygulama olarak ekleyin.' }
            Remove-WuyKisayol $eski
            $liste.Remove($eski) | Out-Null
        }
    } else {
        $U.Id = [guid]::NewGuid().ToString('N').Substring(0, 12)
        $U.Olusturma = (Get-Date).ToString('yyyy-MM-dd HH:mm')
    }

    New-Item -ItemType Directory -Force (Get-WuyProfilYolu $U.Id) | Out-Null
    if ($SimgeBayt) { Save-WuySimge $SimgeBayt (Get-WuySimgeYolu $U.Id) }
    if ($U.Motor -eq 'gecko') { Initialize-WuyGeckoProfil $U }
    foreach ($y in (Get-WuyKisayolYollari $U)) { Write-WuyKisayol $U $y }

    $liste.Add($U)
    Save-WuyUygulamaListesi ($liste | Sort-Object Ad)
    $U
}

function Remove-WuyUygulama($U, [switch]$ProfiliSil) {
    Remove-WuyKisayol $U
    $simge = Get-WuySimgeYolu $U.Id
    if (Test-Path -LiteralPath $simge) { Remove-Item -LiteralPath $simge -Force }
    Save-WuyUygulamaListesi (Get-WuyUygulama | Where-Object Id -ne $U.Id)
    if ($ProfiliSil) {
        $p = Get-WuyProfilYolu $U.Id
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction Stop }
    }
}

function Start-WuyUygulama($U, [switch]$Eklentiler) {
    if ($Eklentiler) {
        $profil = Get-WuyProfilYolu $U.Id
        $arg = if ($U.Motor -eq 'chromium') {
            "--user-data-dir=`"$profil`" --no-first-run --no-default-browser-check"
        } else { "-profile `"$profil`" -new-window about:addons" }
        Start-Process -FilePath $U.Exe -ArgumentList $arg
    } else {
        Start-Process -FilePath $U.Exe -ArgumentList (Get-WuyArguman $U)
    }
}

# ---------------------------------------------------------------- Görev çubuğu kimliği (AUMID)
# Uygulamanın kendi penceresi ile Başlat menüsü kısayolu aynı kimliği taşır; böylece görev çubuğunda
# pwsh/konsol yerine bu uygulama olarak gruplanır ve sabitlenince kısayoldan açılır.

function Initialize-WuyYerel {
    if ('Wuy.Yerel' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Wuy {
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
        void GetCount(out uint c);
        void GetAt(uint i, out PropertyKey k);
        void GetValue(ref PropertyKey k, out PropVariant v);
        void SetValue(ref PropertyKey k, ref PropVariant v);
        void Commit();
    }
    [StructLayout(LayoutKind.Sequential, Pack = 4)]
    struct PropertyKey { public Guid FmtId; public uint Pid; }
    [StructLayout(LayoutKind.Explicit)]
    struct PropVariant { [FieldOffset(0)] public ushort Vt; [FieldOffset(8)] public IntPtr Deger; }

    public static class Yerel {
        [DllImport("shell32.dll", PreserveSig = false)]
        public static extern void SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);

        [DllImport("shell32.dll", PreserveSig = false)]
        static extern void SHGetPropertyStoreFromParsingName([MarshalAs(UnmanagedType.LPWStr)] string yol,
            IntPtr bc, int bayrak, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IPropertyStore ps);

        [DllImport("dwmapi.dll")]
        public static extern int DwmSetWindowAttribute(IntPtr pencere, int oznitelik, ref int deger, int boyut);

        [DllImport("shell32.dll", PreserveSig = false)]
        static extern void SHGetPropertyStoreForWindow(IntPtr pencere, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IPropertyStore ps);

        // Mağazadan kurulan pwsh'ın paket kimliği süreç kimliğini ezer; pencereye yazılan kimlik ikisinden de önce gelir.
        public static void PencereKimligi(IntPtr pencere, string id) {
            Guid iid = typeof(IPropertyStore).GUID;
            IPropertyStore ps;
            SHGetPropertyStoreForWindow(pencere, ref iid, out ps);
            KimlikYaz(ps, id);
        }

        delegate bool PencereIslevi(IntPtr h, IntPtr l);
        [DllImport("user32.dll")] static extern bool EnumWindows(PencereIslevi f, IntPtr l);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool SetProp(IntPtr h, string ad, IntPtr deger);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr GetProp(IntPtr h, string ad);
        [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int komut);
        [DllImport("user32.dll")] static extern IntPtr GetLastActivePopup(IntPtr h);
        [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);

        public static void PencereIsaretle(IntPtr pencere, string isaret) { SetProp(pencere, isaret, (IntPtr)1); }

        // İşaretli pencereyi (açık bir alt penceresi varsa onu) öne getirir. Pencere yoksa false.
        public static bool OneGetir(string isaret) {
            IntPtr bulunan = IntPtr.Zero;
            EnumWindows((h, l) => {
                if (GetProp(h, isaret) == IntPtr.Zero || !IsWindowVisible(h)) return true;
                bulunan = h; return false;
            }, IntPtr.Zero);
            if (bulunan == IntPtr.Zero) return false;
            if (IsIconic(bulunan)) ShowWindow(bulunan, 9 /* SW_RESTORE */);
            SetForegroundWindow(GetLastActivePopup(bulunan));
            return true;
        }

        public static void KisayolKimligi(string lnk, string id) {
            Guid iid = typeof(IPropertyStore).GUID;
            IPropertyStore ps;
            SHGetPropertyStoreFromParsingName(lnk, IntPtr.Zero, 2 /* GPS_READWRITE */, ref iid, out ps);
            KimlikYaz(ps, id);
        }

        static void KimlikYaz(IPropertyStore ps, string id) {
            var k = new PropertyKey { FmtId = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Pid = 5 };
            var v = new PropVariant { Vt = 31 /* VT_LPWSTR */, Deger = Marshal.StringToCoTaskMemUni(id) };
            try { ps.SetValue(ref k, ref v); ps.Commit(); }
            finally { Marshal.FreeCoTaskMem(v.Deger); Marshal.ReleaseComObject(ps); }
        }
    }
}
'@
}

function New-WuyKayit {
    [pscustomobject]@{
        Id = ''; Ad = ''; Url = 'https://'; TarayiciAd = ''; Exe = ''; Motor = ''
        Pencere = 'sayfa'; SekmeId = ''; Masaustu = $false; Olusturma = ''
    }
}
