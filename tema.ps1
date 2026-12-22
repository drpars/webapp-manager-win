<#
  tema.ps1 — uygulamanın temaları

  WebUygulamaYoneticisi.ps1 bu dosyayı dot-source eder. Kendi başına bir şey yapmaz, diske yazmaz.

  Klasik temalar WPF'in yerleşik Fluent temasıdır (ThemeMode). Paletli temalar da onun üzerine kurulur:
  Fluent sözlüğündeki bütün fırçalar kopyalanır ve renkleri palete çevrilir. Böylece menü, düğme, liste ve
  metin kutuları tek tek anahtar yazmadan aynı renk ailesinden olur.
  Mica (duvar kağıdından renk alan zemin) kapalıdır; açılan menüler Mica almadığı için renkler tutmuyordu.
#>

# WPF yüklenmeden önce ayarlanmalı
[AppContext]::SetSwitch('Switch.System.Windows.Appearance.DisableFluentThemeWindowBackdrop', $true)

# Zemin: pencere · Panel: açılan menü, ipucu · Derin: odaktaki metin kutusu · Yazi · Vurgu · VurguYazi: vurgu üstündeki yazı
$script:WuyPaletler = @{
    'Tokyo Night'      = @{ Temel = 'Dark';  Zemin = '#1A1B26'; Panel = '#24283B'; Derin = '#16161E'
                            Yazi  = '#C0CAF5'; Vurgu = '#7AA2F7'; VurguYazi = '#1A1B26' }
    'Tokyo Night Açık' = @{ Temel = 'Light'; Zemin = '#E1E2E7'; Panel = '#EDEEF3'; Derin = '#F5F6FA'
                            Yazi  = '#343B58'; Vurgu = '#2E7DE9'; VurguYazi = '#FFFFFF' }
}
$script:WuyPaletSozlugu = $null

function Get-WuyTemaModu([string]$Ad) {
    $p = $script:WuyPaletler[$Ad]
    if ($p) { return [Windows.ThemeMode]::new($p.Temel) }
    switch ($Ad) {
        'Klasik Açık' { [Windows.ThemeMode]::Light }
        'Klasik Koyu' { [Windows.ThemeMode]::Dark }
        default       { [Windows.ThemeMode]::System }
    }
}

# Fluent rengini paletteki karşılığına çevirir; saydamlık korunur. Durum renkleri (sarı, kırmızı, yeşil) aynen kalır.
function Convert-WuyRenk([Windows.Media.Color]$C, $P, $VurguRenkleri, [string]$Anahtar) {
    $rgb = '{0:X2}{1:X2}{2:X2}' -f $C.R, $C.G, $C.B
    $gri = $C.R -eq $C.G -and $C.G -eq $C.B
    $hedef = if ($rgb -in $VurguRenkleri) { $P.Vurgu }
        elseif (-not $gri) { return $C }
        elseif ($Anahtar -match 'OnAccentFill|^AccentButtonForeground|CheckGlyph|KnobFillOn|ForegroundChecked') { $P.VurguYazi }
        elseif ($P.Temel -eq 'Dark') {
            if ($C.R -eq 0xFF) { $P.Yazi }
            elseif ($C.R -eq 0) { return $C }            # gölge ve çerçeveler
            elseif ($C.R -eq 0x20) { $P.Zemin }
            elseif ($C.R -lt 0x20) { $P.Derin }
            else { $P.Panel }
        }
        else {
            if ($C.R -eq 0) { $P.Yazi }
            elseif ($C.R -eq 0xFF -and $C.A -lt 0xFF) { return $C }   # yarı saydam beyaz yüzeyler zemini açar
            elseif ($C.R -eq 0xFF) { $P.Derin }
            elseif ($C.R -ge 0xF9) { $P.Panel }
            elseif ($C.R -ge 0xE0) { $P.Zemin }
            else { return $C }
        }
    $h = [Windows.Media.ColorConverter]::ConvertFromString($hedef)
    [Windows.Media.Color]::FromArgb($C.A, $h.R, $h.G, $h.B)
}

function New-WuyPaletSozlugu($Kaynak, $P) {
    $vurgular = foreach ($n in 'AccentColor', 'AccentColorLight1', 'AccentColorLight2', 'AccentColorLight3',
                               'AccentColorDark1', 'AccentColorDark2', 'AccentColorDark3') {
        $c = [Windows.SystemColors]::$n; '{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B
    }
    $s = [Windows.ResourceDictionary]::new()
    foreach ($k in @($Kaynak.Keys)) {
        $f = $Kaynak[$k]
        if ($f -isnot [Windows.Media.SolidColorBrush] -and $f -isnot [Windows.Media.GradientBrush]) { continue }
        $y = $f.Clone()
        if ($y -is [Windows.Media.SolidColorBrush]) { $y.Color = Convert-WuyRenk $f.Color $P $vurgular $k }
        else { foreach ($d in $y.GradientStops) { $d.Color = Convert-WuyRenk $d.Color $P $vurgular $k } }
        if ($k -like 'ListBoxItemSelectedBackground*') { $y.Opacity = $f.Opacity * 0.6 }   # seçili satırda yazı okunaklı kalsın
        $y.Freeze()
        $s[$k] = $y.psobject.BaseObject
    }
    # Açılan menü ve ipucu: açık temada da pencereden ayrışan panel rengi
    $panel = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($P.Panel)); $panel.Freeze()
    foreach ($k in 'ComboBoxDropDownBackground', 'ContextMenuBackground', 'FlyoutBackground', 'ToolTipBackground', 'ToolTipBackgroundBrush') {
        $s[$k] = $panel.psobject.BaseObject
    }
    $zemin = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($P.Zemin)); $zemin.Freeze()
    $s['SolidBackgroundFillColorBaseBrush'] = $zemin.psobject.BaseObject
    $s
}

# Başlık çubuğunu pencerenin zemin rengine boyar (Windows varsayılanı duvar kağıdından ton alıyor).
# Windows 10'da etkisizdir.
function Set-WuyBaslikRengi($Pencere) {
    try {
        $h = [Windows.Interop.WindowInteropHelper]::new($Pencere).Handle
        if ($h -eq [IntPtr]::Zero -or $Pencere.Background -isnot [Windows.Media.SolidColorBrush]) { return }
        $renk = ConvertTo-WuyColorRef $Pencere.Background.Color
        $p = $script:WuyPaletler[$script:WuyTemaAdi]
        $yazi = if ($p) { ConvertTo-WuyColorRef ([Windows.Media.ColorConverter]::ConvertFromString($p.Yazi)) } else { -1 }  # -1: Windows varsayılanı
        [void][Wuy.Yerel]::DwmSetWindowAttribute($h, 35, [ref]$renk, 4)   # DWMWA_CAPTION_COLOR
        [void][Wuy.Yerel]::DwmSetWindowAttribute($h, 36, [ref]$yazi, 4)   # DWMWA_TEXT_COLOR
    } catch { }
}

function ConvertTo-WuyColorRef([Windows.Media.Color]$C) { [int]$C.R -bor ([int]$C.G -shl 8) -bor ([int]$C.B -shl 16) }

# Pencere zeminini temaya bağlar. Zemin değişince (tema seçimi ya da "Sistem"de Windows'un teması) başlık da boyanır.
function Register-WuyTemaPenceresi($Pencere) {
    $ozellik = [Windows.Controls.Control]::BackgroundProperty
    $Pencere.SetResourceReference($ozellik, 'SolidBackgroundFillColorBaseBrush')
    $Pencere.Add_SourceInitialized({ param($s) Set-WuyBaslikRengi $s })
    [ComponentModel.DependencyPropertyDescriptor]::FromProperty($ozellik, [Windows.Window]).AddValueChanged(
        $Pencere, { param($s) Set-WuyBaslikRengi $s })
}

function Set-WuyTema($Uygulama, [string]$Ad) {
    $script:WuyTemaAdi = $Ad
    $sozlukler = $Uygulama.Resources.MergedDictionaries
    if ($script:WuyPaletSozlugu) { [void]$sozlukler.Remove($script:WuyPaletSozlugu); $script:WuyPaletSozlugu = $null }
    $Uygulama.ThemeMode = Get-WuyTemaModu $Ad
    $p = $script:WuyPaletler[$Ad]
    if ($p) {
        $fluent = $sozlukler | Where-Object { "$($_.Source)" -like '*PresentationFramework.Fluent*' } | Select-Object -First 1
        if ($fluent) {
            $script:WuyPaletSozlugu = New-WuyPaletSozlugu $fluent $p
            $sozlukler.Add($script:WuyPaletSozlugu)
        }
    }
}
