# Headset Auto Switch

[Türkçe](#türkçe) · [English](#english)

## English

Windows does not switch audio when you turn a wireless headset on or off: the USB dongle stays plugged in, so the headset output always looks "connected". This script asks the headset itself (through [HeadsetControl](https://github.com/Sapd/HeadsetControl)) whether it is on, and sets the default output:

- headset on (battery reported as available or charging) → headset output
- headset off → speakers

It checks once per second and switches only when the headset state changes, so a device you choose by hand stays chosen until the headset is turned on or off again.

### Supported headsets

Any headset that HeadsetControl can read the battery of. See its [device list](https://github.com/Sapd/HeadsetControl#supported-devices). Tested with SteelSeries Arctis Nova 5 on Windows 11.

### Setup

1. On this page click **Code → Download ZIP**, then right-click the ZIP → **Extract All**.
2. Turn your headset on and double-click **`install.cmd`** in the extracted folder. If Windows warns that the file came from the internet, choose **Run** (or **More info → Run anyway**).
3. It downloads HeadsetControl from its [official releases](https://github.com/Sapd/HeadsetControl/releases) (checked against the published sha256), lists your audio outputs and asks two questions: which number is your headset, which is your speakers. The guess in `[ ]` is usually right: press Enter to accept it.

Done: it runs now and starts by itself at every sign-in. Keep the folder where it is (moving it breaks the startup shortcut; run `install.cmd` again after a move).

Remove: double-click **`uninstall.cmd`**.

HeadsetControl is not bundled in this repo; it is GPL-3.0 and is downloaded from its authors' releases. Advanced, without questions:
```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -HeadsetOutput '*(SteelSeries Arctis Nova 5)' -SpeakerOutput '*(Realtek(R) Audio)'
```
Other options: `-Headset '*Name*'` (if HeadsetControl sees several headsets), `-Interval <seconds>`, `-HeadsetControl <path to exe>`.

### Troubleshooting

Read `headset-auto-switch.log` in this folder. Every switch and error is written there (the same message is not repeated every second; the file rotates to `.log.old` at 1 MB).

- `output not found: ...` → the device name changed or a wrong number was picked. Run `install.cmd` again.
- `headsetcontrol.exe not found` → run `install.cmd` again (it downloads it).
- Never switches to the headset → run `headsetcontrol.exe -b -o json` with the headset on; `battery.status` must be `BATTERY_AVAILABLE` or `BATTERY_CHARGING`.
- Test one round without installing: `powershell -ExecutionPolicy Bypass -File .\headset-auto-switch.ps1 -Once`

Uses the undocumented Windows `IPolicyConfig` interface to set the default device (the same one many audio switchers use); a future Windows update could break it.

## Türkçe

Kablosuz kulaklığı açıp kapatınca Windows sesi değiştirmez: USB alıcı takılı kaldığı için kulaklık çıkışı hep "bağlı" görünür. Bu betik kulaklığın açık olup olmadığını [HeadsetControl](https://github.com/Sapd/HeadsetControl) ile kulaklığın kendisine sorar ve varsayılan çıkışı ayarlar:

- kulaklık açık (pil "var" ya da "şarj oluyor") → kulaklık
- kulaklık kapalı → hoparlör

Saniyede bir bakar, yalnız kulaklığın durumu değişince geçer. Arada elle seçtiğin aygıta, kulaklık yeniden açılıp kapanana kadar dokunmaz.

### Desteklenen kulaklıklar

HeadsetControl'ün pilini okuyabildiği her kulaklık: [aygıt listesi](https://github.com/Sapd/HeadsetControl#supported-devices). Windows 11'de SteelSeries Arctis Nova 5 ile denendi.

### Kurulum

1. Bu sayfada **Code → Download ZIP**'e bas, ZIP'e sağ tıkla → **Tümünü ayıkla**.
2. Kulaklığı aç, çıkan klasörde **`install.cmd`** dosyasına çift tıkla. Windows "internetten geldi" diye uyarırsa **Çalıştır** (ya da **Ek bilgi → Yine de çalıştır**) de.
3. HeadsetControl'ü [resmî sürümlerinden](https://github.com/Sapd/HeadsetControl/releases) indirir (yayınlanan sha256 ile karşılaştırır), ses çıkışlarını listeler ve iki soru sorar: kulaklığın kaç numara, hoparlörün kaç numara. `[ ]` içindeki tahmin genelde doğrudur, Enter'a basman yeter.

Bitti: hemen çalışır, her oturum açılışında kendiliğinden başlar. Klasörü yerinde bırak (taşırsan açılış kısayolu bozulur; taşıdıktan sonra `install.cmd`'yi yeniden çalıştır).

Kaldırma: **`uninstall.cmd`** dosyasına çift tıkla.

HeadsetControl bu depoda yok; GPL-3.0 lisanslı, yazarlarının sürüm sayfasından indirilir. İleri düzey, soru sormadan:
```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -HeadsetOutput '*(SteelSeries Arctis Nova 5)' -SpeakerOutput '*(Realtek(R) Audio)'
```
Diğer seçenekler: `-Headset '*Ad*'` (HeadsetControl birden çok kulaklık görüyorsa), `-Interval <saniye>`, `-HeadsetControl <exe yolu>`.

### Sorun giderme

Bu klasördeki `headset-auto-switch.log` dosyasına bak. Her geçiş ve hata oraya yazılır (aynı mesaj her saniye tekrar yazılmaz; dosya 1 MB'ı geçince `.log.old` olur).

- `output not found: ...` → aygıt adı değişmiş ya da yanlış numara seçilmiş. `install.cmd`'yi yeniden çalıştır.
- `headsetcontrol.exe not found` → `install.cmd`'yi yeniden çalıştır (indirir).
- Kulaklığa hiç geçmiyor → kulaklık açıkken `headsetcontrol.exe -b -o json` çalıştır; `battery.status` `BATTERY_AVAILABLE` ya da `BATTERY_CHARGING` olmalı.
- Kurmadan tek tur dene: `powershell -ExecutionPolicy Bypass -File .\headset-auto-switch.ps1 -Once`

Varsayılan aygıtı Windows'un belgelenmemiş `IPolicyConfig` arayüzüyle değiştirir (çoğu ses değiştirici aynısını kullanır); ileride bir Windows güncellemesi bozabilir.

## License

MIT, see [LICENSE](LICENSE). HeadsetControl is a separate GPL-3.0 project and is not included.
