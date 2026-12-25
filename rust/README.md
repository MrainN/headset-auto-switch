# Kulaklık Otomatik Geçiş (Rust sürümü)

Kulaklık Otomatik Geçiş'in asıl programı (sürüm 1.1.1): tek, küçük bir exe. Kulaklık açılınca Windows ses çıkışını kulaklığa, kapanınca hoparlöre (ya da bağlı Bluetooth kulaklığa) geçirir. PowerShell ya da Visual C++ paketi gerekmez, pencere açmaz. (1.0.x sürümleri PowerShell betiğiydi; 1.1.0'dan beri betik yok, yalnız bu exe var.)

Kurulum için kökteki `README.md`'ye bak: ZIP, GitHub'daki Releases kısmından iner. Exe imzasız olduğu için Windows SmartScreen uyarabilir (Ek bilgi → Yine de çalıştır).

## Derleme

```
cargo build --release
```

Çıktı: `target\release\headset-auto-switch.exe` (yaklaşık 400 KB).
Kontrol: `cargo clippy --release`

`.cargo\config.toml` C çalışma kitaplığını exe'nin içine gömer (`+crt-static`), bu yüzden exe `vcruntime140.dll` ya da `api-ms-win-crt-*` istemez; yalnız Windows'un kendi DLL'lerini kullanır. Kurulum ZIP'ini kökteki `build-zip.ps1` üretir (bu derlemeyi kendisi yapar).

## Çalışma

`headsetcontrol.exe` önce exe'nin yanında aranır, sonra PATH'te. Log dosyası da exe'nin yanına yazılır: `headset-auto-switch.log` (1 MB'ı geçince `.old` olur). Döngü modunda her okumadan sonra exe'nin yanına `durum.json` da yazar (`on`, `battery`, `charging`, `time`); Pil Göstergesi kulaklığa kendisi sormayıp bunu okur.

Arctis Nova 5 / 5X'te sürekli sorgu yoktur: alıcının HID arayüzü 5'ten kendiliğinden yolladığı haberler dinlenir (`B9` açık/kapalı, `B7` pil, `BB` şarj). HeadsetControl yalnız açılışta, alıcı takılınca ve uykudan sonra çalışır.

## Bayraklar

Kurulum betiği ve kısayol bu adları kullanır (`-HeadsetOutput` ya da `--headset-output`, ikisi de olur):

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

Dikkat: kurulu exe çalışırken ikinci bir örneği döngü modunda (`--once`/`--list` olmadan) çalıştırma; ikisi birbirine karşı çıkışı değiştirir.
