# Kulaklık Otomatik Geçiş (Headset Auto Switch)

Kablosuz kulaklığını açınca Windows sesi kulaklığa, kapatınca hoparlöre kendiliğinden geçer.

## ⬇️ [İndir: HeadsetAutoSwitch.zip](https://github.com/MrainN/headset-auto-switch/releases/latest/download/HeadsetAutoSwitch.zip)

*English below.*

## Kurulum (1 dakika)

1. Yukarıdaki **İndir** bağlantısına tıkla. `HeadsetAutoSwitch.zip` iner.
2. ZIP'e sağ tıkla → **Tümünü ayıkla**. (ZIP'in içinden çalıştırma; önce ayıkla.)
3. Kulaklığını aç. Çıkan klasörde **`KURULUM`** (`KURULUM.cmd`) dosyasına çift tıkla. Başka dosyaya dokunmana gerek yok; `dosyalar` klasörünü kurulum kullanır.
   Windows "internetten geldi" diye uyarırsa **Çalıştır** (ya da **Ek bilgi → Yine de çalıştır**) de.
4. Açılan pencere ses çıkışlarını numaralı listeler ve iki soru sorar: kulaklığın kaç numara, hoparlörün kaç numara. Köşeli parantez `[ ]` içindeki tahmin genelde doğrudur, Enter'a basman yeter.

Bitti. Hemen çalışır ve her oturum açılışında kendiliğinden başlar. Program kendi klasörüne (`%LOCALAPPDATA%\HeadsetAutoSwitch`) kurulur; indirdiğin ZIP'i ve klasörü silebilirsin.

**Kaldırma:** Ayarlar → Uygulamalar → Yüklü uygulamalar → **Kulaklık Otomatik Geçiş** → Kaldır. Ya da indirdiğin klasördeki **`KALDIR`** (`KALDIR.cmd`) dosyasına çift tıkla.

## Ne yapar

Kablosuz kulaklığı açıp kapatınca Windows sesi değiştirmez: USB alıcı takılı kaldığı için kulaklık çıkışı hep "bağlı" görünür. Bu program kulaklığın açık olup olmadığını [HeadsetControl](https://github.com/Sapd/HeadsetControl) ile kulaklığın kendisine sorar ve varsayılan çıkışı ayarlar:

- kulaklık açık (pil "var" ya da "şarj oluyor") → kulaklık
- kulaklık kapalı → hoparlör

Saniyede bir bakar, yalnız kulaklığın durumu değişince geçer. Arada elle seçtiğin aygıta, kulaklık yeniden açılıp kapanana kadar dokunmaz.

**Desteklenen kulaklıklar:** HeadsetControl'ün pilini okuyabildiği her kulaklık: [aygıt listesi](https://github.com/Sapd/HeadsetControl#supported-devices). Windows 11'de SteelSeries Arctis Nova 5 ile denendi.

HeadsetControl'ü ayrıca indirmene gerek yok: kurulum onu kendisi indirir (resmî GitHub sürümünden, sha256 kontrolüyle).

## Sorun giderme

`%LOCALAPPDATA%\HeadsetAutoSwitch\headset-auto-switch.log` dosyasına bak (Win+R'ye bas, `%LOCALAPPDATA%\HeadsetAutoSwitch` yaz, Enter: klasör açılır). Her geçiş ve hata oraya yazılır; aynı mesaj her saniye tekrar yazılmaz, dosya 1 MB'ı geçince `.log.old` olur.

- `output not found: ...` → aygıt adı değişmiş ya da yanlış numara seçilmiş. `KURULUM.cmd`'yi yeniden çalıştır.
- `headsetcontrol.exe not found` → `KURULUM.cmd`'yi yeniden çalıştır (indirir).
- Kulaklığa hiç geçmiyor → kulaklık açıkken `headsetcontrol.exe -b -o json` çalıştır; `battery.status` `BATTERY_AVAILABLE` ya da `BATTERY_CHARGING` olmalı.

İleri düzey, soru sormadan kurulum:
```powershell
powershell -ExecutionPolicy Bypass -File .\dosyalar\install.ps1 -HeadsetOutput '*(SteelSeries Arctis Nova 5)' -SpeakerOutput '*(Realtek(R) Audio)'
```
Diğer seçenekler: `-Headset '*Ad*'` (HeadsetControl birden çok kulaklık görüyorsa), `-Interval <saniye>`, `-HeadsetControl <exe yolu>`.

Varsayılan aygıtı Windows'un belgelenmemiş `IPolicyConfig` arayüzüyle değiştirir (çoğu ses değiştirici aynısını kullanır); ileride bir Windows güncellemesi bozabilir.

---

## English

Turn your wireless headset on and Windows audio switches to it; turn it off and it switches back to your speakers.

**[Download HeadsetAutoSwitch.zip](https://github.com/MrainN/headset-auto-switch/releases/latest/download/HeadsetAutoSwitch.zip)**

### Setup

1. Click the download link above.
2. Right-click the ZIP → **Extract All** (do not run it from inside the ZIP).
3. Turn your headset on and double-click **`KURULUM`** (`KURULUM.cmd`, "install") in the extracted folder. If Windows warns that the file came from the internet, choose **Run** (or **More info → Run anyway**).
4. It lists your audio outputs and asks two questions: which number is your headset, which is your speakers. The guess in `[ ]` is usually right: press Enter to accept it.

Done: it runs now and starts by itself at every sign-in. It installs into `%LOCALAPPDATA%\HeadsetAutoSwitch`, so you can delete the downloaded ZIP and folder.

**Remove:** Settings → Apps → Installed apps → **Kulaklık Otomatik Geçiş** → Uninstall. Or double-click **`KALDIR`** (`KALDIR.cmd`, "uninstall") in the downloaded folder.

### What it does

Windows does not switch audio when you turn a wireless headset on or off: the USB dongle stays plugged in, so the headset output always looks "connected". This asks the headset itself (through [HeadsetControl](https://github.com/Sapd/HeadsetControl)) whether it is on, and sets the default output: headset on (battery available or charging) → headset, off → speakers. It checks once per second and switches only when the headset state changes, so a device you pick by hand stays until the headset is turned on or off again.

Supported headsets: any headset whose battery HeadsetControl can read ([device list](https://github.com/Sapd/HeadsetControl#supported-devices)). Tested with SteelSeries Arctis Nova 5 on Windows 11. You do not need to download HeadsetControl yourself: the installer gets it (official GitHub release, sha256-checked).

### Troubleshooting

Read `%LOCALAPPDATA%\HeadsetAutoSwitch\headset-auto-switch.log`. Every switch and error is written there (the same message is not repeated every second; rotates to `.log.old` at 1 MB).

- `output not found: ...` → the device name changed or a wrong number was picked. Run `KURULUM.cmd` again.
- `headsetcontrol.exe not found` → run `KURULUM.cmd` again (it downloads it).
- Never switches to the headset → run `headsetcontrol.exe -b -o json` with the headset on; `battery.status` must be `BATTERY_AVAILABLE` or `BATTERY_CHARGING`.

Advanced, without questions: `powershell -ExecutionPolicy Bypass -File .\dosyalar\install.ps1 -HeadsetOutput '*(Your Headset)' -SpeakerOutput '*(Your Speakers)'`. Other options: `-Headset '*Name*'`, `-Interval <seconds>`, `-HeadsetControl <path to exe>`.

Uses the undocumented Windows `IPolicyConfig` interface to set the default device (the same one many audio switchers use); a future Windows update could break it.

## Lisans / License

MIT, bkz. / see [LICENSE](LICENSE). HeadsetControl ayrı bir GPL-3.0 projesidir ve pakete dahil değildir / is a separate GPL-3.0 project and is not included.
