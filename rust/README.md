# Kulaklık Otomatik Geçiş (Rust sürümü)

`headset-auto-switch.ps1` ile aynı işi yapan tek bir küçük exe. Kulaklık açılınca Windows ses çıkışını kulaklığa, kapanınca hoparlöre (ya da bağlı Bluetooth kulaklığa) geçirir. PowerShell gerekmez, pencere açmaz.

## Derleme

```
cargo build --release
```

Çıktı: `target\release\headset-auto-switch.exe` (yaklaşık 270 KB).
Kontrol: `cargo clippy --release`

## Çalışma

`headsetcontrol.exe` önce exe'nin yanında aranır, sonra PATH'te. Log dosyası da exe'nin yanına yazılır: `headset-auto-switch.log` (1 MB'ı geçince `.old` olur).

## Bayraklar

PowerShell sürümüyle aynı adlar çalışır (`-HeadsetOutput` ya da `--headset-output`, ikisi de olur):

| Bayrak | Anlamı | Varsayılan |
|---|---|---|
| `-HeadsetOutput` | Kulaklık çıkışının adı (joker `*` olur) | `*(SteelSeries Arctis Nova 5)` |
| `-SpeakerOutput` | Hoparlör çıkışının adı | `*(Realtek(R) Audio)` |
| `-Headset` | HeadsetControl cihaz adı | `*` |
| `-HeadsetControl` | headsetcontrol.exe yolu | exe'nin yanı, sonra PATH |
| `-Interval` | Kontrol aralığı (saniye) | 1 |
| `-Bluetooth` | `1` Bluetooth kulaklığı izle, `0` yok say | 1 |
| `--once` | Bir kez kontrol et, ne yaptığını yaz, çık | |
| `--dry-run` | `--once` ile birlikte: kararı yazar ama çıkışı DEĞİŞTİRMEZ | |
| `--list` | Ses çıkışlarının adlarını yazar | |

`--once` ve `--list` sonucu ekrana yazar (log dosyasına değil). Normal çalışmada ekran yok, her şey log dosyasına gider.

Güvenli deneme (hiçbir şeyi değiştirmez):

```
headset-auto-switch.exe --once --dry-run
```

Dikkat: PowerShell sürümü çalışırken Rust sürümünü döngü modunda (bayraksız) çalıştırma; ikisi birbirine karşı çıkışı değiştirir.

## Başlangıç girişini exe'ye çevirme (sonra, elle)

Şu an başlangıç kısayolu `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\HeadsetAutoSwitch.lnk` ve PowerShell'i çalıştırıyor. Geçmek için:

1. Çalışan PowerShell sürümünü kapat (Görev Yöneticisi'nde komut satırında `headset-auto-switch.ps1` geçen `powershell.exe`).
2. `headset-auto-switch.exe` dosyasını `%LOCALAPPDATA%\HeadsetAutoSwitch\` içine kopyala (`headsetcontrol.exe` zaten orada).
3. `HeadsetAutoSwitch.lnk` kısayolunun özelliklerinde:
   - Hedef: `C:\Users\<sen>\AppData\Local\HeadsetAutoSwitch\headset-auto-switch.exe -HeadsetOutput "*(SteelSeries Arctis Nova 5)" -SpeakerOutput "*(Realtek(R) Audio)"`
   - Başlangıç yeri: `%LOCALAPPDATA%\HeadsetAutoSwitch`
4. Kısayola çift tıkla ya da oturumu kapatıp aç.

Geri dönmek için kısayolu eski haline (powershell.exe ... -File ...ps1) çevir. Ayarlar > Uygulamalar'daki kaldırma girişi PowerShell sürümünü kaldırır; ona dokunulmadı.
