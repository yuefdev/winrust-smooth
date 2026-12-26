[← English](../README.md) · [ZIP indir](https://github.com/yuefdev/winrust-smooth/archive/refs/heads/main.zip)

# WinRust masaüstü, Smooth görev çubuğu

WinRust’ın masaüstünü ve dosya yöneticisini kullanırken altta yalnızca Smooth görünsün istiyorsan bu araç iki başlangıç görevini kontrol eder. İstersen görevleri kapatır ve önceki durumlarını kaydeder.

**İkinci çubuk neden geri geliyor?** [Smooth, Windows görev çubuğunu gizliyor.](https://github.com/fursonek/smooth/blob/v0.5.0/crates/platform/src/taskbar.rs#L91-L120) WinRust’ın kendi çubuğu da kapalıysa [ReShell bunu arıza olarak yorumluyor](https://github.com/HuhDept/WinRust/blob/v0.8.9/ReShell/src/watchdog.rs#L109-L154). Windows çubuğunu geri getirip `topbar` uygulamasını tekrar açabiliyor. Bu yüzden yalnızca `topbar` görevini kapatmak yetmeyebiliyor.

## Hazırlık

1. Windows 11 x64 üzerinde [WinRust](https://github.com/HuhDept/WinRust) ve [Smooth](https://github.com/fursonek/smooth) standart konumlarında kurulu olmalı. Araç bu uygulamaları indirmez. Güvenlik yazılımın bir dosyayı engellerse devam etmeden önce uyarıyı yayıncıyla çöz.
2. Smooth’da **Settings → General** altında **Start with Windows** ve **Replace the taskbar** seçeneklerini aç. **Bar → Place on the screen** ayarını **Bottom** yap. Smooth’un açıldığını kontrol et.
3. ZIP’i çıkar. [WinRust-Smooth.ps1](../WinRust-Smooth.ps1) ve [Taskbar.ps1](../Taskbar.ps1) dosyalarını incele. İki dosyayı aynı klasörde tut ve o klasörde PowerShell 5.1 veya 7 aç.

Depoyu Git ile de indirebilirsin. Kurumun betik çalıştırmayı sınırlıyorsa kurum politikasına uy.

~~~powershell
git clone https://github.com/yuefdev/winrust-smooth.git
Set-Location winrust-smooth
~~~

## Önce kontrol et

```powershell
.\WinRust-Smooth.ps1
.\WinRust-Smooth.ps1 UseSmooth -WhatIf
```

İki komut da ayarlarını değiştirmez. `SmoothStartsAtLogon`, `ReplacesTaskbar` ve `BottomEdge` için `True` görmelisin. `TopbarEnabled` ve `ReShellEnabled` zaten `False` ise yapman gereken başka bir işlem yok.

## Smooth’a geç

Aynı Windows hesabında PowerShell’i **yönetici olarak** açıp dosyaların bulunduğu klasörde çalıştır.

```powershell
.\WinRust-Smooth.ps1 UseSmooth
```

Araç ilk durumu gösterir. İki görevin açık veya kapalı olduğunu `%LOCALAPPDATA%\winrust-smooth-v1.json` dosyasına kaydeder. Ardından görevleri kapatır ve sonucu doğrular. Hata olursa değişiklikleri geri almayı dener ve yedeği saklar.

**Hazır olduğunda oturumu kapatıp yeniden aç.** Çalışan uygulamalarına dokunulmaz. Kontrol komutunu tekrar çalıştırdığında iki WinRust görevi de `False` görünmeli.

## Geri dön

Smooth’da **Start with Windows** seçeneğini kapatıp uygulamadan çık. Aynı hesapla yönetici PowerShell’inde aşağıdaki komutu çalıştır. Ardından oturumu kapatıp aç.

```powershell
.\WinRust-Smooth.ps1 Restore
```

Araç görevleri kaydedilen durumlarına döndürür. Sonucu doğrulayınca yedeği siler. Yedek yoksa görev durumlarını tahmin etmez. Smooth’dan çıktıktan sonra Windows çubuğu gizli kalırsa Smooth’un kendi kurtarma komutunu kullanabilirsin.

```powershell
& "$env:LOCALAPPDATA\Programs\Smooth\smooth.exe" --restore
```

## Desteklenen kurulum

- Smooth için standart kurulum yolu, kullanıcıya ait başlangıç kaydı ve uygulamanın yazdığı `config.toml` biçimi kontrol edilir. Taşınabilir sürümler ve özel başlatma komutları kapsam dışıdır.
- Araç yalnızca mevcut kullanıcıya ait `\topbar` ve `\reshell` görevlerini kabul eder. Her birinde tek oturum açma tetikleyicisi ve `%ProgramFiles%\topbar` altında beklenen program olmalı. Farklı bir görev tanımında işlem durur.
- WinRust güncellemesi görevleri yeniden oluşturabilir. Güncellemeden sonra tekrar kontrol et.
- Windows 11 Insider 26300, WinRust 0.8.9 ve Smooth 0.5.0 üzerinde durum kontrolünü ve Smooth’u kapatıp yeniden açmayı doğruladık. Yazma ve geri alma işlemlerini [örnek görevlerle](../tests/Tests.ps1) test ettik. Tam oturum kapatma ve açma döngüsünü denemedik.

Bağımsız bir topluluk aracıdır. Kapak görseli temsilidir.
