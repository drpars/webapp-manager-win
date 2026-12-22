# Web Uygulaması Yöneticisi

Web sitelerini Windows'ta **ayrı profilli masaüstü uygulamalarına** çeviren küçük bir araç.
Linux Mint'in Webapp Manager'ından esinlenildi. PowerShell 7 ve WPF ile yazıldı, klasik ve Tokyo Night temaları var (açık ve koyu).

<p>
  <img src="docs/tokyo-night.png" width="49%" alt="Tokyo Night">
  <img src="docs/tokyo-night-acik.png" width="49%" alt="Tokyo Night Açık">
  <img src="docs/koyu.png" width="49%" alt="Klasik Koyu">
  <img src="docs/acik.png" width="49%" alt="Klasik Açık">
</p>

## Ne yapar?

- **Kurulu tarayıcıları bulur:** Edge, Chrome, Brave, Vivaldi, Firefox, Zen, LibreWolf…
  Bunun için Windows'un tarayıcı listesine ve scoop klasörüne bakar.
- **Her web uygulamasına ayrı bir tarayıcı profili açar.** Eklentiler, çerezler, oturumlar ve geçmiş
  ana tarayıcından ve birbirinden ayrı kalır.
- **Başlat menüsüne kısayol koyar**, istersen masaüstüne de. Kısayol `Başlat menüsü\Programlar\Web Uygulamaları` klasörüne gider.
- **Simgeyi sitenin kendisinden alır** (`<link rel="icon">`, `apple-touch-icon.png`, `favicon.ico`).
  Simge PNG, JPG ya da ICO dosyasından da seçilebilir.
- **Eklentiler ve profil** düğmesi, uygulamanın profilini tam tarayıcı penceresinde açar. Eklentiler oradan kurulur.

| Tarayıcı türü | Profil | Pencere |
|---|---|---|
| Chromium (Edge, Chrome, Brave, Vivaldi) | `--user-data-dir` | `--app`: adres çubuğu olmayan uygulama penceresi |
| Firefox tabanlı (Firefox, Zen, LibreWolf) | `-profile` | Profile yazılan `userChrome.css` araç çubuklarını gizler |

**Pencere türü** her uygulama için ayrı seçilir:

| Tür | Görünüm | Tarayıcı |
|---|---|---|
| Yalnızca sayfa | Başlık çubuğu ve site | hepsi |
| Düğmeli | Geri, ileri, yenile, adres, uzantılar; başlık çubuğuyla tek satırda | yalnızca Firefox |
| Tam pencere | Adres çubuğu ve eklenti düğmeleri | hepsi |

"Düğmeli", Firefox'un kendi web uygulaması penceresidir (`-taskbar-tab`), ama uygulamanın ayrı profilinde açılır.

<p>
  <img src="docs/koyu.duzenle.png" width="49%" alt="Düzenleme penceresi">
  <img src="docs/koyu.sil.png" width="49%" alt="Silme sorusu">
</p>

## Temalar

**Sistem** (Windows'un açık/koyu ayarını izler), **Klasik Açık**, **Klasik Koyu**, **Tokyo Night** ve **Tokyo Night Açık**.
Pencere ve menüler aynı paleti kullanır, duvar kağıdından renk almaz. Paletler `tema.ps1` dosyasındaki `$WuyPaletler` tablosundadır.

## Gereksinimler

- Windows 10 veya 11
- [PowerShell 7.5 veya üstü](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows).
  Fluent teması (`ThemeMode`) için .NET 9 veya üstü gerekir.

## Kurulum

```powershell
git clone https://github.com/drpars/webapp-manager-win.git
cd webapp-manager-win
pwsh -NoProfile -File .\kur.ps1            # Başlat menüsüne "Web Uygulaması Yöneticisi" ekler
pwsh -NoProfile -File .\kur.ps1 -Masaustu  # masaüstüne de
```

Kısayol uygulamayı konsol penceresi açmadan başlatır. Görev çubuğuna sabitlenebilir. Yönetici yetkisi gerekmez.

Kurmadan denemek için:

```powershell
pwsh -NoProfile -File .\WebUygulamaYoneticisi.ps1
```

## Nereye yazar?

| Yer | İçerik |
|---|---|
| `%LOCALAPPDATA%\WebUygulamaYoneticisi\` | `uygulamalar.json`, `ayarlar.json`, `simgeler\`, `profiller\<id>\` |
| `Başlat menüsü\Programlar\Web Uygulamaları\` | Web uygulaması kısayolları |
| `Başlat menüsü\Programlar\Web Uygulaması Yöneticisi.lnk` | Uygulamanın kendi kısayolu (`kur.ps1`) |

Kayıt defterine ve tarayıcıların asıl profillerine dokunmaz.

## Kaldırma

```powershell
pwsh -NoProfile -File .\kur.ps1 -Kaldir
Remove-Item -Recurse "$env:LOCALAPPDATA\WebUygulamaYoneticisi"                          # profiller dahil her şey
Remove-Item -Recurse "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Web Uygulamaları"
```

## Bilinen sınırlar

- "Yalnızca sayfa" ve "Tam pencere" türündeki Firefox uygulamaları görev çubuğunda tarayıcının kendi grubunda görünür.
  "Düğmeli" pencere ve kısayolu kendi kimliğini taşır.
- Firefox "Düğmeli" pencerenin parametresini dışarıdan kullanım için belgelemiyor; Firefox 162 ile denendi.
  Bir güncelleme bozarsa uygulamayı düzenleyip başka bir pencere türü seç, profil korunur.
- Zen'de araç çubuğu gizleme denenmedi.
- SVG simgeler desteklenmiyor.

## Geliştirme

```powershell
pwsh -NoProfile -File .\test\test-cekirdek.ps1 -Ag   # çekirdek işlevleri geçici klasörde dener
pwsh -NoProfile -File .\araclar\olustur-simge.ps1    # simge.ico'yu yeniden çizer
```

`WebUygulamaYoneticisi.ps1 -VeriKlasoru <klasör> -KisayolKlasoru <klasör> -Tema 'Tokyo Night' -EkranGoruntusu <png>`
gerçek verilere dokunmadan pencereleri çizip resmini kaydeder.

---

**English:** A small PowerShell 7 + WPF tool for Windows, inspired by Linux Mint's Webapp Manager.
It turns websites into desktop apps. Each app runs in its own browser profile, Chromium-based or Firefox-based,
and gets a Start menu shortcut. Classic and Tokyo Night themes are included, each in light and dark. The UI is in Turkish.

## Lisans

[MIT](LICENSE)
