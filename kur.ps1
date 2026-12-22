<#
  kur.ps1 — Web Uygulaması Yöneticisi'ni Başlat menüsüne ekler ya da kaldırır.

  Ne yapar:
    Başlat menüsü\Programlar\Web Uygulaması Yöneticisi.lnk kısayolunu oluşturur (-Masaustu ile masaüstüne de).
    Kısayol uygulamayı konsol penceresi açmadan başlatır (conhost --headless) ve uygulamanın
    görev çubuğu kimliğini (AUMID) taşır; böylece görev çubuğuna sabitlenebilir.
    Yönetici yetkisi gerekmez; kayıt defterine dokunmaz.

  Kullanım:
    pwsh -NoProfile -File kur.ps1              kısayolu kur / güncelle
    pwsh -NoProfile -File kur.ps1 -Masaustu    masaüstüne de koy
    pwsh -NoProfile -File kur.ps1 -Kaldir      kısayolları kaldır (uygulamanın verilerine dokunmaz)
#>
#Requires -Version 7.5
param([switch]$Masaustu, [switch]$Kaldir, [string]$KisayolKlasoru)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'cekirdek.ps1')

$ad = 'Web Uygulaması Yöneticisi'
$klasorler = @(if ($KisayolKlasoru) { $KisayolKlasoru } else { [Environment]::GetFolderPath('Programs') })
if ($Masaustu) { $klasorler += [Environment]::GetFolderPath('Desktop') }
$yollar = @($klasorler | ForEach-Object { Join-Path $_ "$ad.lnk" })

if ($Kaldir) {
    $yollar += Join-Path ([Environment]::GetFolderPath('Desktop')) "$ad.lnk"
    foreach ($y in $yollar | Select-Object -Unique) {
        if (Test-Path -LiteralPath $y) { Remove-Item -LiteralPath $y -Force; "Kaldırıldı: $y" }
    }
    return
}

# Sürümden bağımsız pwsh yolu: Microsoft Store kurulumunda uygulama takma adı, yoksa PATH'teki pwsh
$pwsh = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\pwsh.exe'
if (-not (Test-Path -LiteralPath $pwsh)) { $pwsh = (Get-Command pwsh -ErrorAction Stop).Source }
$betik = Join-Path $PSScriptRoot 'WebUygulamaYoneticisi.ps1'
$conhost = Join-Path $env:windir 'System32\conhost.exe'

Initialize-WuyYerel
$kabuk = New-Object -ComObject WScript.Shell
foreach ($y in $yollar) {
    New-Item -ItemType Directory -Force (Split-Path $y) | Out-Null
    $k = $kabuk.CreateShortcut($y)
    $k.TargetPath = $conhost
    $k.Arguments = "--headless `"$pwsh`" -NoProfile -WindowStyle Hidden -File `"$betik`""
    $k.WorkingDirectory = $PSScriptRoot
    $k.IconLocation = "$(Join-Path $PSScriptRoot 'simge.ico'),0"
    $k.Description = 'Web sitelerini ayrı profilli masaüstü uygulamasına çevirir'
    $k.Save()
    [Wuy.Yerel]::KisayolKimligi($y, $script:WuyAumid)
    $kimlik = (New-Object -ComObject Shell.Application).NameSpace((Split-Path $y)).ParseName((Split-Path $y -Leaf)).ExtendedProperty('System.AppUserModel.ID')
    "Kuruldu: $y"
    "  Kimlik: $kimlik $(if ($kimlik -eq $script:WuyAumid) { '(TAMAM)' } else { '(BEKLENEN: ' + $script:WuyAumid + ')' })"
}
