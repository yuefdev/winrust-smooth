[← English](../README.md) · [ZIP indir](https://github.com/yuefdev/winrust-smooth/archive/refs/heads/main.zip) · [Windows testleri](https://github.com/yuefdev/winrust-smooth/actions)

# WinRust masaüstü, Smooth görev çubuğu

WinRust’ın masaüstünü ve dosya yöneticisini kullanırken altta yalnızca Smooth görünsün istiyorsan bu araç Windows hesabının başlangıç ayarlarını düzenler. İki uygulamanın da kurulu olması gerekir.

**İlk sürümü kullandığın hâlde iki çubuk mu açılıyor?** Yeni sürümü indirip `UseSmooth` komutunu tekrar çalıştır. Eski yedeği sakla. [`rs-overlay` görevi](https://github.com/HuhDept/WinRust/blob/v0.8.9/plugins/rs-shell/src/overlay.rs#L95-L106), `topbar` ve `reshell` görevleri kapalı olsa bile iki uygulamayı doğrudan başlatır. [Smooth, Windows çubuğunu gizlediğinde](https://github.com/fursonek/smooth/blob/v0.5.0/crates/platform/src/taskbar.rs#L91-L120) [ReShell](https://github.com/HuhDept/WinRust/blob/v0.8.9/ReShell/src/watchdog.rs#L109-L154) çubuğu tekrar açabilir.

## Oturum açınca ne değişiyor?

| Başlangıç kaydı | `UseSmooth` sonrasında |
| --- | --- |
| `topbar`, `reshell`, `rs-overlay` | Üç görev de silinmeden devre dışı bırakılır. |
| `WinRust-DesktopOnly` | `rs-overlay` kuruluysa 4 saniye sonra `rust-explorer.exe --desktop` çalışır. |
| `Smooth-Taskbar` | 6 saniye sonra `smooth.exe` normal kullanıcı yetkisiyle açılır. |
| Smooth’un eski Run kaydı | İkinci kez başlamaması için kaldırılır. Smooth’daki **Start with Windows** seçeneğini kapalı bırak. |

Süreler Görev Zamanlayıcı’da ayarlanan gecikmelerdir. Gerçek açılış süresi değişebilir. `rs-overlay` kapandığında WinRust’ın masaüstünü çökme sonrası yeniden açma, bazı klavye kısayolları ve gece ışığı zamanlama özellikleri devre dışı kalabilir. Windows kabuğunu Explorer yönetmeye devam eder. Görev Yöneticisi’nde `--watch` ile çalışan ikinci Smooth işlemi uygulamanın kurtarma yardımcısıdır.

## Kontrol ve kurulum

1. Windows 11 x64 üzerinde PowerShell 5.1 veya 7 kullan. [WinRust](https://github.com/HuhDept/WinRust) ve [Smooth](https://github.com/fursonek/smooth) standart konumlarında kurulu olmalı. Smooth’u aç. **Settings → General → Replace the taskbar** seçeneğini etkinleştir. **Bar → Place on the screen** ayarını **Bottom** yap.
2. ZIP’i çıkar veya depoyu Git ile indir. [WinRust-Smooth.ps1](../WinRust-Smooth.ps1) ve [Taskbar.ps1](../Taskbar.ps1) dosyalarını incele. İkisini aynı klasörde tut ve o klasörde PowerShell aç.
3. Aşağıdaki komutlarla mevcut durumu ve önerilen değişiklikleri ayarlarına dokunmadan kontrol et.

```powershell
.\WinRust-Smooth.ps1
.\WinRust-Smooth.ps1 UseSmooth -WhatIf
```

`ReadyForNextLogon` değeri `True` ise kontrol edilen başlangıç ayarları zaten uygun. Aksi hâlde aynı Windows hesabında, aynı klasörde PowerShell’i **yönetici olarak** aç ve şu komutu çalıştır.

```powershell
.\WinRust-Smooth.ps1 UseSmooth
```

**Hazır olduğunda oturumu kapatıp yeniden aç.** Araç çalışan uygulamaları kapatmaz. Kontrolü tekrarla. `rs-overlay` kuruluysa üç eski görev kapalı, iki yeni görev açık ve `SmoothRunEntry` değeri `Missing` olmalı. Ekranda tek çubuk olduğunu kontrol et. WinRust güncellemesi eski çubuğu geri getirirse kontrolü ve gerekirse kurulumu tekrarla.

## Geri al

Smooth’dan çık. Aynı hesapta yönetici PowerShell’i açıp önce değişiklikleri önizle, sonra geri yükle.

```powershell
.\WinRust-Smooth.ps1 Restore -WhatIf
.\WinRust-Smooth.ps1 Restore
```

Smooth daha önce Run kaydıyla açılıyorsa geri yükleme bu kaydı da geri getirir. Yalnızca WinRust kullanacaksan geri yüklemeden sonra Smooth’da **Start with Windows** seçeneğini kapat, uygulamadan çık ve oturumu kapatıp aç.

- İlk değişiklikte başlangıç ayarları `%LOCALAPPDATA%\winrust-smooth-v2.json` dosyasına kaydedilir. Tekrar çalıştırmak bu yedeğin üzerine yazmaz. `winrust-smooth-v1.json` da varsa `topbar` ve `reshell` için ilk sürümde kaydedilen durumlar kullanılır. Geri yükleme doğrulanınca yedekler silinir. Yedek yoksa işlem durur.
- Araç değişiklikleri doğrular. Hata olursa önceki duruma dönmeyi dener ve yedeği korur. Beklenmedik görev tanımı veya özel Smooth Run komutu varsa işlem durur. `rs-overlay` yoksa masaüstü başlatma düzenine dokunulmaz.
- Mevcut kullanıcının standart kök görevleri ve `%LOCALAPPDATA%\Programs\Smooth\smooth.exe` desteklenir. Diğer başlatıcılar, taşınabilir kurulumlar ve özel Windows kabukları kontrol kapsamı dışındadır. Araç uygulama indirmez, Smooth ayar dosyasını değiştirmez.

## Doğrulama

Windows 11 Insider 26300, WinRust 0.8.9 ve Smooth 0.5.0 üzerinde görevleri elle başlattık. Durum kontrolünü ve ekranda yalnızca Smooth çubuğunun göründüğünü doğruladık. Tam oturum kapatma ve açma döngüsünü denemedik. [Testler](../tests/Tests.ps1) görev tanımlarını oluşturur ve değişiklik, hata, sürüm geçişi ve geri alma senaryolarını örnek verilerle sınar. Yönetici yetkisi olmadan `.\tests\Tests.ps1` ile çalıştırabilirsin.

Bağımsız bir topluluk aracıdır. Kapak görseli temsilidir.
