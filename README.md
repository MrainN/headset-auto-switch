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

1. Download `headsetcontrol-windows-x86_64.exe` from [HeadsetControl releases](https://github.com/Sapd/HeadsetControl/releases) and put it in this folder, renamed to `headsetcontrol.exe`. It is not bundled here; HeadsetControl is GPL-3.0 and is distributed by its authors.
2. Check that it sees your headset (with the headset on):
   ```powershell
   .\headsetcontrol.exe -b
   ```
3. List your Windows output names:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\headset-auto-switch.ps1 -List
   ```
4. Install with your names (wildcards `*` allowed). This adds a shortcut to your Startup folder and starts it now:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1 -HeadsetOutput '*(SteelSeries Arctis Nova 5)' -SpeakerOutput '*(Realtek(R) Audio)'
   ```
   If HeadsetControl sees more than one headset, add `-Headset '*Name*'` (matched against HeadsetControl's `product`/`device` name).
   Other options: `-Interval <seconds>`, `-HeadsetControl <path to exe>`.

Remove: `powershell -ExecutionPolicy Bypass -File .\uninstall.ps1`

### Troubleshooting

Read `headset-auto-switch.log` in this folder. Every switch and error is written there (the same message is not repeated every second; the file rotates to `.log.old` at 1 MB).

- `output not found: ...` → the name does not match. Run with `-List` and reinstall with the right name.
- `headsetcontrol.exe not found` → step 1.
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

1. [HeadsetControl sürümlerinden](https://github.com/Sapd/HeadsetControl/releases) `headsetcontrol-windows-x86_64.exe` dosyasını indir, adını `headsetcontrol.exe` yapıp bu klasöre koy. Depoda yok: HeadsetControl GPL-3.0 lisanslı, kendi yazarları dağıtıyor.
2. Kulaklık açıkken görüyor mu bak: `.\headsetcontrol.exe -b`
3. Windows çıkış adlarını listele: `powershell -ExecutionPolicy Bypass -File .\headset-auto-switch.ps1 -List`
4. Kendi adlarınla kur (`*` joker olur). Başlangıç klasörüne kısayol ekler ve hemen başlatır:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1 -HeadsetOutput '*(SteelSeries Arctis Nova 5)' -SpeakerOutput '*(Realtek(R) Audio)'
   ```
   HeadsetControl birden çok kulaklık görüyorsa `-Headset '*Ad*'` ekle. Diğer seçenekler: `-Interval <saniye>`, `-HeadsetControl <exe yolu>`.

Kaldırma: `powershell -ExecutionPolicy Bypass -File .\uninstall.ps1`

### Sorun giderme

Bu klasördeki `headset-auto-switch.log` dosyasına bak. Her geçiş ve hata oraya yazılır (aynı mesaj her saniye tekrar yazılmaz; dosya 1 MB'ı geçince `.log.old` olur).

- `output not found: ...` → ad uymuyor. `-List` ile doğru adı bul, o adla yeniden kur.
- `headsetcontrol.exe not found` → 1. adım.
- Kulaklığa hiç geçmiyor → kulaklık açıkken `headsetcontrol.exe -b -o json` çalıştır; `battery.status` `BATTERY_AVAILABLE` ya da `BATTERY_CHARGING` olmalı.
- Kurmadan tek tur dene: `powershell -ExecutionPolicy Bypass -File .\headset-auto-switch.ps1 -Once`

Varsayılan aygıtı Windows'un belgelenmemiş `IPolicyConfig` arayüzüyle değiştirir (çoğu ses değiştirici aynısını kullanır); ileride bir Windows güncellemesi bozabilir.

## License

MIT, see [LICENSE](LICENSE). HeadsetControl is a separate GPL-3.0 project and is not included.
