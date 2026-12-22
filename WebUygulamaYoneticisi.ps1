<#
  WebUygulamaYoneticisi.ps1 — web sitelerini ayrı profilli masaüstü uygulamasına çeviren küçük araç

  Çalıştırma:  pwsh -NoProfile -File WebUygulamaYoneticisi.ps1   (Başlat menüsü kısayolu için: kur.ps1)
  Ne değiştirir (yalnızca arayüzde Kaydet/Sil'e basılınca):
    %LOCALAPPDATA%\WebUygulamaYoneticisi\   uygulama kayıtları, ayarlar, simgeler, tarayıcı profilleri
    Başlat menüsü\Programlar\Web Uygulamaları\   kısayollar (istenirse Masaüstü'ne de)
  Kayıt defterine, tarayıcıların kendi profillerine ve sistem ayarlarına dokunmaz.

  Test parametreleri: -VeriKlasoru / -KisayolKlasoru başka klasöre yönlendirir,
  -EkranGoruntusu <png> pencereyi çizip resmini kaydeder ve kapanır,
  -Tema Sistem|'Klasik Açık'|'Klasik Koyu'|'Tokyo Night'|'Tokyo Night Açık'.
#>
#Requires -Version 7.5
param(
    [string]$VeriKlasoru,
    [string]$KisayolKlasoru,
    [string]$EkranGoruntusu,
    [ValidateSet('Sistem', 'Klasik Açık', 'Klasik Koyu', 'Tokyo Night', 'Tokyo Night Açık')][string]$Tema
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'cekirdek.ps1')
. (Join-Path $PSScriptRoot 'tema.ps1')
Set-WuyKlasor $VeriKlasoru $KisayolKlasoru

# Görev çubuğunda pwsh yerine bu uygulama olarak görünmek için (kur.ps1 kısayola aynı kimliği yazar)
try { Initialize-WuyYerel; [Wuy.Yerel]::SetCurrentProcessExplicitAppUserModelID($script:WuyAumid) } catch { }

# Aynı veri klasörüyle ikinci kez açılırsa yeni pencere yerine var olan öne gelir.
$ozet = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($script:WuyVeri.ToLowerInvariant()))).Substring(0, 16)
$pencereIsareti = "$script:WuyAumid.$ozet"
if (-not $EkranGoruntusu) {
    $ilk = $false
    $tekKopya = [Threading.Mutex]::new($true, "Local\$pencereIsareti", [ref]$ilk)
    if (-not $ilk) {
        # İlk kopya henüz penceresini açmamış olabilir
        foreach ($i in 1..40) { if ([Wuy.Yerel]::OneGetir($pencereIsareti)) { break }; Start-Sleep -Milliseconds 200 }
        return
    }
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Drawing

# ---------------------------------------------------------------- Yardımcılar

$script:WuyPencereSimgesi = $null
$simgeDosyasi = Join-Path $PSScriptRoot 'simge.ico'
if (Test-Path -LiteralPath $simgeDosyasi) {
    try { $script:WuyPencereSimgesi = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]$simgeDosyasi) } catch { }
}

function ConvertFrom-WuyXaml([string]$Xaml) {
    $p = [Windows.Markup.XamlReader]::Parse($Xaml)
    if ($script:WuyPencereSimgesi) { $p.Icon = $script:WuyPencereSimgesi }
    Register-WuyTemaPenceresi $p
    $p
}

function Get-WuyResimKaynagi([string]$Dosya) {
    if (-not $Dosya -or -not (Test-Path -LiteralPath $Dosya)) { return $null }
    try {
        if ([IO.Path]::GetExtension($Dosya) -eq '.exe') {
            $ikon = [Drawing.Icon]::ExtractAssociatedIcon($Dosya)
            $k = [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ikon.Handle, [Windows.Int32Rect]::Empty,
                [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
            $k.Freeze(); return $k
        }
        Get-WuyBaytResmi ([IO.File]::ReadAllBytes($Dosya))
    } catch { $null }
}

# En büyük kareyi seçer. PowerShell sarmalayıcısı (PSObject) WPF bağlamasını bozduğu için
# çıplak nesne döndürülür ve dondurulur.
function Get-WuyBaytResmi([byte[]]$Bayt) {
    try {
        $kod = [Windows.Media.Imaging.BitmapDecoder]::Create([IO.MemoryStream]::new($Bayt), 'None', 'OnLoad')
        $en = $null
        foreach ($f in $kod.Frames) { if (-not $en -or $f.PixelWidth -gt $en.PixelWidth) { $en = $f } }
        if ($en.CanFreeze) { $en.Freeze() }
        , $en.psobject.BaseObject
    } catch { $null }
}

# Temalı soru/uyarı penceresi (Windows MessageBox uygulama temasını almıyor).
# $Dugmeler: sırayla @{ Ad = 'anahtar'; Yazi = 'Düğme yazısı'; Vurgu = $true; Iptal = $true }
# Dönen değer: basılan düğmenin Ad'ı; pencere kapatılırsa Iptal düğmesininki (yoksa $null).
$soruXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="460" SizeToContent="Height" ResizeMode="NoResize"
        WindowStartupLocation="CenterOwner" ShowInTaskbar="False">
  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <Grid Margin="24,20,24,20">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="Auto"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>
      <TextBlock x:Name="Ikon" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="28"
                 VerticalAlignment="Top" Margin="0,2,16,0"/>
      <StackPanel Grid.Column="1">
        <TextBlock x:Name="Baslik" FontSize="18" FontWeight="SemiBold" TextWrapping="Wrap"/>
        <TextBlock x:Name="Mesaj" Margin="0,8,0,0" TextWrapping="Wrap" Opacity="0.85"/>
      </StackPanel>
    </Grid>
    <Border Grid.Row="1" x:Name="Alt" Padding="24,16">
      <StackPanel x:Name="Dugmeler" Orientation="Horizontal" HorizontalAlignment="Right"/>
    </Border>
  </Grid>
</Window>
'@

function Show-WuySoru($Sahip, [string]$Baslik, [string]$Mesaj, [object[]]$Dugmeler,
                      [ValidateSet('Soru', 'Uyari', 'Sil')][string]$Tur = 'Soru') {
    $w = ConvertFrom-WuyXaml $soruXaml
    if ($Sahip) { $w.Owner = $Sahip }
    $w.Title = 'Web Uygulaması Yöneticisi'
    $w.FindName('Baslik').Text = $Baslik
    $w.FindName('Mesaj').Text = $Mesaj
    $ikon = $w.FindName('Ikon')
    $ikon.Text = switch ($Tur) { 'Uyari' { [char]0xE7BA } 'Sil' { [char]0xE74D } default { [char]0xE9CE } }
    $renk = switch ($Tur) { 'Soru' { 'AccentTextFillColorPrimaryBrush' } default { 'SystemFillColorCautionBrush' } }
    $f = $w.TryFindResource($renk); if ($f) { $ikon.Foreground = $f }
    $zemin = $w.TryFindResource('LayerFillColorDefaultBrush')
    if ($zemin) { $w.FindName('Alt').Background = $zemin }

    $sonuc = @{ Ad = ($Dugmeler | Where-Object { $_.Iptal } | Select-Object -First 1).Ad }
    $panel = $w.FindName('Dugmeler')
    foreach ($d in $Dugmeler) {
        $b = [Windows.Controls.Button]::new()
        $b.Content = $d.Yazi; $b.MinWidth = 96; $b.Margin = [Windows.Thickness]::new(8, 0, 0, 0)
        $b.Tag = $d.Ad
        if ($d.Vurgu) { Use-WuyAccent $b }
        if ($d.Iptal) { $b.IsCancel = $true }
        $b.Add_Click({ param($s) $sonuc.Ad = $s.Tag; $w.Close() })
        [void]$panel.Children.Add($b)
    }
    if ($script:WuySoruGoruntusu) {
        $w.Add_ContentRendered({ Save-WuyGoruntu $w $script:WuySoruGoruntusu; $w.Close() })
    }
    [void]$w.ShowDialog()
    $sonuc.Ad
}

function Show-WuyHata([string]$Mesaj, $Sahip) {
    Show-WuySoru $Sahip 'Bir sorun oldu' $Mesaj @(@{ Ad = 'tamam'; Yazi = 'Tamam'; Vurgu = $true; Iptal = $true }) -Tur Uyari | Out-Null
}

function Use-WuyAccent($Dugme) {
    $s = $Dugme.TryFindResource('AccentButtonStyle')
    if ($s) { $Dugme.Style = $s }
}

# ---------------------------------------------------------------- Ana pencere

$anaXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Web Uygulaması Yöneticisi" Width="780" Height="540" MinWidth="620" MinHeight="400"
        WindowStartupLocation="CenterScreen">
  <Grid Margin="20">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <DockPanel Grid.Row="0" Margin="0,0,0,14">
      <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
        <TextBlock Text="Tema" VerticalAlignment="Center" Margin="0,0,8,0" Opacity="0.75"/>
        <ComboBox x:Name="Tema" Width="170"/>
      </StackPanel>
      <StackPanel>
        <TextBlock Text="Web Uygulamaları" FontSize="22" FontWeight="SemiBold"/>
        <TextBlock x:Name="Ozet" Opacity="0.7" Margin="0,2,0,0"/>
      </StackPanel>
    </DockPanel>

    <Grid Grid.Row="1">
      <ListBox x:Name="Liste" HorizontalContentAlignment="Stretch"
               ScrollViewer.HorizontalScrollBarVisibility="Disabled">
        <ListBox.ItemTemplate>
          <DataTemplate>
            <Grid Margin="4,6">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="44"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <Image Source="{Binding Simge}" Width="32" Height="32" VerticalAlignment="Center"
                     RenderOptions.BitmapScalingMode="HighQuality"/>
              <StackPanel Grid.Column="1" VerticalAlignment="Center">
                <TextBlock Text="{Binding Ad}" FontSize="15" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                <TextBlock Text="{Binding Alt}" Opacity="0.7" TextTrimming="CharacterEllipsis"/>
              </StackPanel>
            </Grid>
          </DataTemplate>
        </ListBox.ItemTemplate>
      </ListBox>
      <TextBlock x:Name="Bos" HorizontalAlignment="Center" VerticalAlignment="Center" Opacity="0.7"
                 TextAlignment="Center" TextWrapping="Wrap"
                 Text="Henüz web uygulaması yok.&#x0a;Bir site eklemek için “Ekle” düğmesine basın."/>
    </Grid>

    <DockPanel Grid.Row="2" Margin="0,14,0,0" LastChildFill="False">
      <Button x:Name="Ekle" Content="Ekle" MinWidth="90" Margin="0,0,8,0"/>
      <Button x:Name="Duzenle" Content="Düzenle" MinWidth="90" Margin="0,0,8,0"/>
      <Button x:Name="Calistir" Content="Aç" MinWidth="70" Margin="0,0,8,0"/>
      <Button x:Name="Eklenti" Content="Eklentiler ve profil" Margin="0,0,8,0"
              ToolTip="Uygulamanın profilini tam tarayıcı penceresinde açar: eklenti kurma ve ayarlar için."/>
      <Button x:Name="Sil" Content="Sil" MinWidth="70"/>
      <Button x:Name="Klasor" Content="Kısayol klasörü" DockPanel.Dock="Right"/>
    </DockPanel>
  </Grid>
</Window>
'@

# ---------------------------------------------------------------- Düzenleme penceresi

$duzenXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Web uygulaması" Width="540" SizeToContent="Height" ResizeMode="NoResize"
        WindowStartupLocation="CenterOwner" ShowInTaskbar="False">
  <StackPanel Margin="24,20">
    <TextBlock Text="Ad" Margin="0,0,0,4"/>
    <TextBox x:Name="Ad"/>
    <TextBlock Text="Adres" Margin="0,12,0,4"/>
    <TextBox x:Name="Url"/>
    <TextBlock Text="Tarayıcı" Margin="0,12,0,4"/>
    <ComboBox x:Name="Tarayici" DisplayMemberPath="Gorunen" HorizontalAlignment="Stretch"/>
    <TextBlock Text="Simge" Margin="0,12,0,4"/>
    <StackPanel Orientation="Horizontal">
      <Border Width="56" Height="56" CornerRadius="6" BorderThickness="1" Opacity="0.95"
              BorderBrush="{DynamicResource {x:Static SystemColors.ActiveBorderBrushKey}}">
        <Image x:Name="Onizleme" Width="40" Height="40" RenderOptions.BitmapScalingMode="HighQuality"/>
      </Border>
      <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="12,0,0,0">
        <Button x:Name="SimgeSite" Content="Siteden al" Margin="0,0,8,0"/>
        <Button x:Name="SimgeDosya" Content="Dosyadan seç…" Margin="0,0,8,0"/>
        <Button x:Name="SimgeVarsayilan" Content="Varsayılan"/>
      </StackPanel>
    </StackPanel>
    <TextBlock Text="Pencere türü" Margin="0,12,0,4"/>
    <ComboBox x:Name="Pencere" DisplayMemberPath="Yazi" HorizontalAlignment="Stretch"/>
    <CheckBox x:Name="Masaustu" Margin="0,14,0,0" Content="Masaüstüne de kısayol koy"/>
    <TextBlock x:Name="Bilgi" Margin="0,12,0,0" TextWrapping="Wrap" Opacity="0.75"/>
    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
      <Button x:Name="Kaydet" Content="Kaydet" MinWidth="90" IsDefault="True" Margin="0,0,8,0"/>
      <Button x:Name="Iptal" Content="İptal" MinWidth="90" IsCancel="True"/>
    </StackPanel>
  </StackPanel>
</Window>
'@

function Show-WuyDuzenle($Kayit, $Sahip) {
    $w = ConvertFrom-WuyXaml $duzenXaml
    $w.Owner = $Sahip
    $e = @{}; foreach ($n in 'Ad', 'Url', 'Tarayici', 'Onizleme', 'SimgeSite', 'SimgeDosya', 'SimgeVarsayilan',
                             'Pencere', 'Masaustu', 'Bilgi', 'Kaydet', 'Iptal') { $e[$n] = $w.FindName($n) }
    Use-WuyAccent $e.Kaydet

    $yeni = -not $Kayit.Id
    $w.Title = if ($yeni) { 'Yeni web uygulaması' } else { "Düzenle: $($Kayit.Ad)" }
    $e.Ad.Text = $Kayit.Ad; $e.Url.Text = $Kayit.Url
    $e.Masaustu.IsChecked = [bool]$Kayit.Masaustu

    $tarayicilar = @(Get-WuyTarayici | ForEach-Object {
        $_ | Add-Member -NotePropertyName Gorunen -NotePropertyValue ("$($_.Ad)  ·  " +
            ($(if ($_.Motor -eq 'chromium') { 'Chromium' } else { 'Firefox tabanlı' }))) -PassThru
    })
    if ($Kayit.Exe -and -not ($tarayicilar | Where-Object Exe -eq $Kayit.Exe)) {
        $tarayicilar += [pscustomobject]@{ Ad = $Kayit.TarayiciAd; Exe = $Kayit.Exe; Motor = $Kayit.Motor
                                           Gorunen = "$($Kayit.TarayiciAd)  ·  (bulunamadı)" }
    }
    $e.Tarayici.ItemsSource = $tarayicilar
    $sec = $tarayicilar | Where-Object Exe -eq $Kayit.Exe | Select-Object -First 1
    $e.Tarayici.SelectedItem = if ($sec) { $sec } else { $tarayicilar | Select-Object -First 1 }
    if (-not $yeni) {
        $e.Bilgi.Text = 'Tarayıcı aynı türden biriyle değiştirilebilir (Chromium ↔ Chromium, Firefox ↔ Firefox); profil korunur.'
    }

    $durum = @{ Bayt = $null; Varsayilan = $false }
    $onizle = {
        $t = $e.Tarayici.SelectedItem
        $e.Onizleme.Source = if ($durum.Bayt) { Get-WuyBaytResmi $durum.Bayt }
            elseif (-not $durum.Varsayilan -and $Kayit.Id -and (Test-Path -LiteralPath (Get-WuySimgeYolu $Kayit.Id))) {
                Get-WuyResimKaynagi (Get-WuySimgeYolu $Kayit.Id) }
            elseif ($t) { Get-WuyResimKaynagi $t.Exe } else { $null }
    }
    $tarayiciDegisti = {
        & $onizle
        # Seçili tür yeni tarayıcıda yoksa ilkine döner
        $tur = if ($e.Pencere.SelectedItem) { $e.Pencere.SelectedItem.Tur } else { $Kayit.Pencere }
        $turler = @(
            [pscustomobject]@{ Tur = 'sayfa'; Yazi = 'Yalnızca sayfa' }
            if ($e.Tarayici.SelectedItem -and (Test-WuyDugmeli $e.Tarayici.SelectedItem.Exe)) {
                [pscustomobject]@{ Tur = 'dugmeli'; Yazi = 'Düğmeli  ·  geri, yenile, uzantılar' }
            }
            [pscustomobject]@{ Tur = 'tam'; Yazi = 'Tam pencere  ·  adres çubuğu ve eklenti düğmeleri' }
        )
        $e.Pencere.ItemsSource = $turler
        $secilen = $turler | Where-Object Tur -eq $tur | Select-Object -First 1
        $e.Pencere.SelectedItem = if ($secilen) { $secilen } else { $turler[0] }
    }
    & $tarayiciDegisti
    $e.Tarayici.Add_SelectionChanged($tarayiciDegisti)

    $e.SimgeSite.Add_Click({
        if (-not (Test-WuyUrl $e.Url.Text)) { $e.Bilgi.Text = 'Önce geçerli bir adres yazın.'; return }
        $e.Bilgi.Text = 'Simge siteden alınıyor…'
        $w.Cursor = [Windows.Input.Cursors]::Wait
        $w.Dispatcher.Invoke([Action] {}, 'Render')
        try {
            $b = Get-WuySiteSimgesi $e.Url.Text.Trim()
            if ($b) { $durum.Bayt = $b; $durum.Varsayilan = $false; & $onizle; $e.Bilgi.Text = 'Simge alındı.' }
            else { $e.Bilgi.Text = 'Sitede kullanılabilir bir simge bulunamadı (SVG desteklenmiyor). Dosyadan seçebilirsiniz.' }
        } finally { $w.Cursor = $null }
    })
    $e.SimgeDosya.Add_Click({
        $d = [Microsoft.Win32.OpenFileDialog]::new()
        $d.Filter = 'Resimler (*.png;*.ico;*.jpg;*.jpeg)|*.png;*.ico;*.jpg;*.jpeg'
        if ($d.ShowDialog($w)) {
            $b = [IO.File]::ReadAllBytes($d.FileName)
            if (Test-WuyResim $b) { $durum.Bayt = $b; $durum.Varsayilan = $false; & $onizle; $e.Bilgi.Text = '' }
            else { $e.Bilgi.Text = 'Bu dosya PNG, JPG veya ICO değil.' }
        }
    })
    $e.SimgeVarsayilan.Add_Click({ $durum.Bayt = $null; $durum.Varsayilan = $true; & $onizle })

    $sonuc = @{ Kayit = $null }
    $e.Kaydet.Add_Click({
        try {
            $t = $e.Tarayici.SelectedItem
            if (-not $t) { throw 'Kurulu bir tarayıcı seçin.' }
            $k = [pscustomobject]@{
                Id = $Kayit.Id; Ad = $e.Ad.Text; Url = $e.Url.Text.Trim(); TarayiciAd = $t.Ad; Exe = $t.Exe
                Motor = $t.Motor; Pencere = $e.Pencere.SelectedItem.Tur; SekmeId = $Kayit.SekmeId; Masaustu = [bool]$e.Masaustu.IsChecked
                Olusturma = $Kayit.Olusturma
            }
            if ($durum.Varsayilan -and $k.Id) {
                $s = Get-WuySimgeYolu $k.Id; if (Test-Path -LiteralPath $s) { Remove-Item -LiteralPath $s -Force }
            }
            $sonuc.Kayit = Save-WuyUygulama $k $durum.Bayt
            $w.DialogResult = $true
        } catch { $e.Bilgi.Text = $_.Exception.Message }
    })

    if ($script:WuyDuzenGoruntusu) {
        $w.Add_ContentRendered({ Save-WuyGoruntu $w $script:WuyDuzenGoruntusu; $w.Close() })
    }
    [void]$w.ShowDialog()
    $sonuc.Kayit
}

# ---------------------------------------------------------------- Uygulama

if (-not [Windows.Application]::Current) { $app = [Windows.Application]::new() } else { $app = [Windows.Application]::Current }
$app.ShutdownMode = 'OnMainWindowClose'
$ayar = Get-WuyAyar
if ($Tema) { $ayar.Tema = $Tema }
Set-WuyTema $app $ayar.Tema

$ana = ConvertFrom-WuyXaml $anaXaml
$ana.Add_SourceInitialized({
    $h = [Windows.Interop.WindowInteropHelper]::new($ana).Handle
    try { [Wuy.Yerel]::PencereKimligi($h, $script:WuyAumid); [Wuy.Yerel]::PencereIsaretle($h, $pencereIsareti) } catch { }
})
$a = @{}; foreach ($n in 'Tema', 'Ozet', 'Liste', 'Bos', 'Ekle', 'Duzenle', 'Calistir', 'Eklenti', 'Sil', 'Klasor') { $a[$n] = $ana.FindName($n) }
Use-WuyAccent $a.Ekle

function Update-WuyListe([string]$SecilecekId) {
    $kayitlar = @(Get-WuyUygulama)
    $ogeler = foreach ($k in $kayitlar) {
        $simge = Get-WuyResimKaynagi (Get-WuySimgeYolu $k.Id)
        if (-not $simge) { $simge = Get-WuyResimKaynagi $k.Exe }
        $tur = switch ($k.Pencere) { 'tam' { 'tam pencere' } 'dugmeli' { 'düğmeli pencere' } default { 'uygulama penceresi' } }
        [pscustomobject]@{ Ad = $k.Ad; Alt = "$($k.Url)   ·   $($k.TarayiciAd), $tur"; Simge = $simge; Kayit = $k }
    }
    $a.Liste.ItemsSource = @($ogeler)
    $a.Bos.Visibility = if ($kayitlar.Count) { 'Collapsed' } else { 'Visible' }
    $a.Ozet.Text = "$($kayitlar.Count) uygulama  ·  her biri kendi tarayıcı profilinde"
    if ($SecilecekId) { $a.Liste.SelectedItem = @($ogeler) | Where-Object { $_.Kayit.Id -eq $SecilecekId } | Select-Object -First 1 }
    $secili = [bool]$a.Liste.SelectedItem
    foreach ($d in 'Duzenle', 'Calistir', 'Eklenti', 'Sil') { $a[$d].IsEnabled = $secili }
}

$a.Liste.Add_SelectionChanged({
    $secili = [bool]$a.Liste.SelectedItem
    foreach ($d in 'Duzenle', 'Calistir', 'Eklenti', 'Sil') { $a[$d].IsEnabled = $secili }
})
$a.Liste.Add_MouseDoubleClick({ if ($a.Liste.SelectedItem) { Start-WuyUygulama $a.Liste.SelectedItem.Kayit } })

$a.Tema.ItemsSource = $script:WuyTemalar
$a.Tema.SelectedItem = $ayar.Tema
$a.Tema.Add_SelectionChanged({
    $ayar.Tema = [string]$a.Tema.SelectedItem
    Set-WuyTema $app $ayar.Tema
    try { Save-WuyAyar $ayar } catch { }
})

$a.Ekle.Add_Click({
    try { $k = Show-WuyDuzenle (New-WuyKayit) $ana; if ($k) { Update-WuyListe $k.Id } }
    catch { Show-WuyHata $_.Exception.Message $ana }
})
$a.Duzenle.Add_Click({
    if (-not $a.Liste.SelectedItem) { return }
    try { $k = Show-WuyDuzenle $a.Liste.SelectedItem.Kayit $ana; if ($k) { Update-WuyListe $k.Id } }
    catch { Show-WuyHata $_.Exception.Message $ana }
})
$a.Calistir.Add_Click({ try { Start-WuyUygulama $a.Liste.SelectedItem.Kayit } catch { Show-WuyHata $_.Exception.Message $ana } })
$a.Eklenti.Add_Click({ try { Start-WuyUygulama $a.Liste.SelectedItem.Kayit -Eklentiler } catch { Show-WuyHata $_.Exception.Message $ana } })
$a.Sil.Add_Click({
    $k = $a.Liste.SelectedItem.Kayit
    $c = Show-WuySoru $ana "'$($k.Ad)' kaldırılsın mı?" ("Kısayolu ve kaydı silinecek.`n`n" +
        "Profil klasöründe bu uygulamanın çerezleri, oturumları ve eklentileri var. Profili de silersen bunlar geri gelmez; " +
        "bırakırsan diskte kalır.") @(
            @{ Ad = 'profil'; Yazi = 'Profille birlikte sil' }
            @{ Ad = 'kisayol'; Yazi = 'Profili bırak'; Vurgu = $true }
            @{ Ad = 'iptal'; Yazi = 'İptal'; Iptal = $true }
        ) -Tur Sil
    if (-not $c -or $c -eq 'iptal') { return }
    try { Remove-WuyUygulama $k -ProfiliSil:($c -eq 'profil') }
    catch { Show-WuyHata "Kısmen kaldırıldı: $($_.Exception.Message)`nTarayıcı penceresi açıksa kapatıp yeniden deneyin." $ana }
    Update-WuyListe
})
$a.Klasor.Add_Click({
    New-Item -ItemType Directory -Force $script:WuyKisayol | Out-Null
    Start-Process explorer.exe -ArgumentList "`"$script:WuyKisayol`""
})

Update-WuyListe

function Save-WuyGoruntu($Pencere, [string]$Dosya) {
        $Pencere.Dispatcher.Invoke([Action] {}, 'ApplicationIdle')
        $kok = $Pencere.Content
        $rtb = [Windows.Media.Imaging.RenderTargetBitmap]::new([int]$kok.ActualWidth, [int]$kok.ActualHeight, 96, 96, 'Pbgra32')
        $gorsel = [Windows.Media.DrawingVisual]::new()
        $dc = $gorsel.RenderOpen()
        $dc.DrawRectangle($Pencere.Background, $null, [Windows.Rect]::new(0, 0, $kok.ActualWidth, $kok.ActualHeight))
        $dc.DrawRectangle([Windows.Media.VisualBrush]::new($kok), $null, [Windows.Rect]::new(0, 0, $kok.ActualWidth, $kok.ActualHeight))
        $dc.Close()
        $rtb.Render($gorsel)
        $enc = [Windows.Media.Imaging.PngBitmapEncoder]::new()
        $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
        $f = [IO.File]::Create($Dosya); $enc.Save($f); $f.Close()
}

if ($EkranGoruntusu) {
    $ana.Add_ContentRendered({
        Save-WuyGoruntu $ana $EkranGoruntusu
        if ($a.Liste.Items.Count) {
            $a.Liste.SelectedIndex = 0
            $script:WuyDuzenGoruntusu = [IO.Path]::ChangeExtension($EkranGoruntusu, '.duzenle.png')
            Show-WuyDuzenle $a.Liste.SelectedItem.Kayit $ana | Out-Null
            # Sil sorusu çizilip kapatılır; kapatma "iptal" sayıldığı için hiçbir şey silinmez.
            $script:WuySoruGoruntusu = [IO.Path]::ChangeExtension($EkranGoruntusu, '.sil.png')
            $a.Sil.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
            $script:WuySoruGoruntusu = [IO.Path]::ChangeExtension($EkranGoruntusu, '.hata.png')
            Show-WuyHata 'Seçilen tarayıcı bulunamadı.' $ana
        }
        $ana.Close()
    })
}

[void]$app.Run($ana)
