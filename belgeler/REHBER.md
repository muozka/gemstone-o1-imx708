# [Rehber] Raspberry Pi Camera Module 3 (IMX708) — Gemstone O1'de donanım ISP'siyle 60 kare/sn

Merhaba,

Raspberry Pi Camera Module 3'ü (Sony IMX708) T3 Gemstone O1'de çalıştırdım ve nasıl yaptığımı adım adım yazmak istedim. Bu sensör T3'ün desteklenen kameralar listesinde yok; sürücüsü ne ana Linux çekirdeğinde ne de TI çekirdeğinde bulunuyor. Aşağıdaki yöntem, T3'ün `camera-isp-sdk` deposunun IMX477 için izlediği yolun IMX708'e uygulanmış hâli.

**Sonuç:** 1536×864 çözünürlükte **59,99 kare/sn** ham görüntü, CSI hattında sıfır hata; görüntü `tiovxisp` ile donanım ISP'sinden (VPAC) geçiyor, otomatik pozlama çalışıyor.

> Bu bir topluluk çalışmasıdır, T3'ün resmî desteği değildir. Neyi ölçtüğümü ve neyin eksik kaldığını en sonda açıkça yazdım. Düzeltme ve katkılara açığım.

---

## 0. Önce büyük resim

Kameranın çalışması için dört parça gerekiyor. Rehberin her bölümü bunlardan birini kuruyor:

| Parça | Ne işe yarar | Bu rehberde |
|---|---|---|
| **Çekirdek sürücüsü** (`imx708.ko`) | Sensörle I2C üzerinden konuşur, kipini ve pozlamasını ayarlar | Raspberry Pi çekirdeğindeki sürücüyü TI çekirdeğine uyarladım |
| **Aygıt ağacı katmanı** (`.dtbo`) | Çekirdeğe "CSI0 yuvasında, şu adreste bir IMX708 var" der | `camera-isp-sdk` ile üretiliyor |
| **ISP ayar dosyaları** (`dcc_viss.bin`, `dcc_2a.bin`) | Donanım ISP'sine siyah seviyesi, renk çözme, beyaz dengesi ayarlarını verir | IMX230 ayarından türetildi |
| **Yamalı `tiovxisp` eklentisi** | TI'ın GStreamer eklentisinin tanımadığı sensörleri kabul etmesini sağlar | T3'ün `camera-isp-sdk` yaması |

İki yol var:

- **Yol A — hazır dosyalarla (10 dakika).** Kartınızdaki çekirdek benimkiyle aynıysa (`uname -r` → `6.12.24-ti`) derleme yapmadan kurarsınız.
- **Yol B — kendiniz derleyerek.** Çekirdeğiniz farklıysa ya da her şeyi kaynaktan üretmek isterseniz.

İkisi de aynı yere varır; 4. bölümden sonrası ortaktır.

## 1. Gerekenler

**Donanım**
- T3 Gemstone O1
- Raspberry Pi Camera Module 3 (standart ya da geniş açı; ben standart modülle denedim)
- **15 pin → 22 pin** kamera kablosu (Raspberry Pi 5 / Zero kablosu). Modüldeki yuva 15 pin (geniş), karttaki 22 pin (dar).

**Yazılım**
- T3'ün Ubuntu 22.04 imajı, TI Edge AI SDK 11.0
- Çekirdek `6.12.24-ti` (Yol A için şart)
- `/boot/uEnv.txt` içinde `k3-am67a-t3-gem-o1-edgeai-apps.dtbo` katmanı etkin olmalı (donanım hızlandırıcıların yazılımı bununla yüklenir)

Çekirdeğinizi denetleyin:

```bash
uname -r
# 6.12.24-ti
```

## 2. Kabloyu takın

**Kart kapalıyken** takın; güç varken takıp çıkarmak modüle zarar verebilir.

- Kamerayı **CSI0** yuvasına takın: iki kamera yuvasından **Ethernet soketine uzak olanı**.
- Kablonun metal temasları yuvanın temaslarına bakmalı; mandalı kaldırın, kabloyu sonuna kadar itin, mandalı bastırın.
- CSI1 (Ethernet'e yakın olan) hatlarını DSI0 ekran çıkışıyla paylaşıyor; bu rehber CSI0 içindir.

> **Sık yapılan hata:** Kablo doğru takılı olsa bile yanlış katman yüklüyken sensör I2C'de **hiç görünmez**. Çünkü modülün gücünü yuvanın CAM_GPIO pini açar ve o pini doğru süren şey katmandır. Yani "i2cdetect boş, kablo bozuk" demeden önce 5. bölümdeki katmanı yükleyin.

## 3. Yol A — hazır dosyalarla kurulum

Bu depoyu kartta klonlayın. Aşağıdaki adımların hepsini `sudo ./kur.sh` tek başına yapar; burada ne yaptığını görmek için elle sırası var (`hazir/` klasöründe):

```bash
# 1) Paket: sürücü, katmanlar, SDK aracı, eklenti yaması
sudo tar -C / --no-same-owner --skip-old-files -xzf camera-isp-sdk-0.1.0-t3-gem-o1.tar.gz

# 2) Düzeltilmiş ISP ayar dosyaları (paketin içindekilerin üzerine)
sudo cp dcc/dcc_viss.bin dcc/dcc_2a.bin /opt/imaging/imx708/linear/

# 3) Sürücüyü çekirdeğe tanıtın
sudo depmod -a
modinfo imx708 | grep vermagic
# vermagic:       6.12.24-ti SMP preempt_rt mod_unload aarch64
```

`vermagic` satırı `uname -r` çıktınızla başlamıyorsa durun ve Yol B'yi izleyin; uyumsuz modül yüklenmez.

> **2. adım neden var?** Paketteki ISP ayarı renk süzgeci düzenini yanlış varsayıyor (bkz. 8. bölüm). `dcc/` klasöründekiler düzeltilmiş hâlidir. Bu adımı atlarsanız görüntüde kırmızı ile mavi yer değiştirir.

Şimdi 5. bölüme geçin.

## 4. Yol B — kendiniz derleyin

Bir x86 Ubuntu 22.04 makinede (WSL de olur). Depodaki `kaynak/` klasörü gerekli her şeyi içeriyor:

```
kaynak/
├── derle.sh                 hepsini yapan betik
├── config.gz                çekirdek yapılandırması (6.12.24-ti; kendinizinkini koyun)
├── port.py                  Raspberry Pi sürücüsüne uyguladığım değişiklikler
└── sensors/imx708/
    ├── driver/imx708.c      uyarlanmış sürücü
    ├── sensor.conf          sensör tanımı (kip, CSI, pozlama/kazanç modeli)
    ├── overlay.dtsi         aygıt ağacı parçası
    └── dcc/linear/          ISP ayar kaynakları (XML)
```

Önce **kendi kartınızın** çekirdek yapılandırmasını alın (benimkiyle aynı imajı kullanıyorsanız ekteki dosya yeter):

```bash
scp kullanici@kart:/proc/config.gz kaynak/config.gz
```

Sonra:

```bash
cd kaynak
sudo ./derle.sh
```

Betik sırasıyla şunları yapar; her birini elle de yapabilirsiniz:

1. Çapraz derleyiciyi ve araçları kurar (`gcc-aarch64-linux-gnu`, `device-tree-compiler` …).
2. `t3gemstone/camera-isp-sdk` deposunu indirir ve `sensors/imx708` klasörünü içine koyar.
3. T3 çekirdek kaynağını **kartta çalışan çekirdeğin commit'inden** indirir (`t3gemstone/linux`, `53c028f880…`), kartın yapılandırmasıyla `modules_prepare` yapar ve sürümün `6.12.24-ti` çıktığını denetler.
4. Sürücüyü derler.
5. ISP ayar dosyalarını ve katmanları üretir (`dcc build`, `overlay build`).
6. Hepsini tek bir `camera-isp-sdk-…tar.gz` paketine koyar.

Çekirdeğiniz farklıysa commit'i ve sürümü siz verin:

```bash
sudo KREV=<çekirdek commit'i> KREL="$(ssh kart uname -r)" ./derle.sh
```

Commit'i karttaki paket sürümünden okuyabilirsiniz: `dpkg -l | grep kernel-image` çıktısındaki `6.12.24+git…+53c028f880` son parçası.

**Yolda öğrendiğim üç tuzak**

- **Windows'ta `git clone` satır sonlarını bozar** ve betikler `python3\r: Permission denied` diye durur. `git -c core.autocrlf=false clone …` kullanın (betik böyle yapıyor).
- **`Module.symvers is missing` / `undefined!` hataları.** Çekirdeğin tamamını derlemediğimiz için simge tablosu yok; `KBUILD_MODPOST_WARN=1` bunu uyarıya çevirir. Çekirdekte `CONFIG_MODVERSIONS` kapalı olduğu için modül yüklenirken simgeler adlarıyla çözülür.
- **Sürüm imzası.** Çekirdek kaynağı karttakiyle aynı commit olmalı ve `make kernelrelease` tam olarak `uname -r` çıktısını vermeli; yoksa modül "Invalid module format" ile reddedilir.

Üretilen paketi karta kopyalayıp açın:

```bash
sudo tar -C / --no-same-owner --skip-old-files -xzf camera-isp-sdk-*.tar.gz
sudo depmod -a
```

## 5. Katmanı etkinleştirin

Önce yedek alın:

```bash
sudo cp /boot/uEnv.txt /boot/uEnv.txt.yedek
sudo nano /boot/uEnv.txt
```

`overlays=` satırında kamera katmanını değiştirin. İmajla gelen `k3-am67a-t3-gem-o1-csi0-imx219.dtbo` varsa onun **yerine**, yoksa satırın sonuna şunu yazın:

```
k3-am67a-t3-gem-o1-csi0-imx708.dtbo
```

Aynı yuva için iki kamera katmanı birlikte olmamalı. Kaydedip yeniden başlatın:

```bash
sudo reboot
```

Açılınca sürücünün sensörü tanıdığını görün:

```bash
sudo dmesg | grep imx708
# imx708 5-001a: camera module ID 0x0301
```

"supply … not found, using dummy regulator" satırları zararsızdır. `failed to read chip id` görürseniz kabloya ve yuvaya (CSI0) bakın.

## 6. `tiovxisp` eklentisini bir kez yamalayın

TI'ın eklentisi yalnızca kendi tanıdığı sensör adlarını kabul eder. T3'ün yaması, eklentinin sensör bilgisini `sensor.conf` dosyasından okumasını sağlar. Kartta, bir kez:

```bash
sudo apt install meson ninja-build
sudo bash -c 'source /opt/t3-edgeai-env; /usr/share/camera-isp-sdk/gst/build.sh'
```

5–10 dakika sürer. Son satır şu olmalı:

```
tiovxisp now accepts camera-isp-sdk sensor descriptors
```

- Betik özgün eklentiyi `libgsttiovx.so.camera-isp-sdk-orig` adıyla yedekler; geri almak için `build.sh --restore`.
- Eklentiyi kullanan çalışan bir uygulamanız varsa önce onu durdurun; dosya çalışırken değişirse uygulama çökebilir.
- `t3-edgeai-dev` paketini **kurmanız gerekmiyor**; bende imajdaki `t3-gem-o1-edgeai` paketiyle çakıştı ve gereken başlık dosyaları zaten yerindeydi.

## 7. Kipi kurun ve ilk görüntüyü alın

Her açılıştan sonra sensörün kipi kurulmalı. Ekteki `imx708-setup.sh` bunu yapar ve sabit aygıt adları oluşturur:

```bash
sudo install -m 755 imx708-setup.sh /usr/local/bin/imx708-setup
sudo imx708-setup
# imx708-setup: 1536x864 60 kare/sn -> /dev/video-imx708-cam0 (/dev/video2), /dev/v4l-imx708-subdev0 (/dev/v4l-subdev2)
```

Her açılışta kendiliğinden çalışsın isterseniz:

```bash
sudo cp imx708-setup.service /etc/systemd/system/
sudo systemctl enable --now imx708-setup
```

> `camera-isp-sdk setup imx708` bu sürücüyle **çalışmaz**: SDK aygıt adını `imx708 5-001a` biçiminde bekliyor, Raspberry Pi sürücüsü ise `imx708` (geniş açıda `imx708_wide`) adını veriyor. Bu yüzden ayrı bir betik kullanıyorum.

**Ham görüntü (ISP'siz) — bağlantıyı sınar:**

```bash
v4l2-ctl -d /dev/video-imx708-cam0 --set-fmt-video=width=1536,height=864,pixelformat=RG10
v4l2-ctl -d /dev/video-imx708-cam0 --stream-mmap --stream-count=300
# <<<<<<<<<<<<<<<< 59.99 fps
```

**ISP'den geçmiş fotoğraf:**

```bash
sudo bash -c 'source /opt/t3-edgeai-env; gst-launch-1.0 -e \
  v4l2src device=/dev/video-imx708-cam0 io-mode=dmabuf-import num-buffers=240 ! queue leaky=2 ! \
  video/x-bayer,width=1536,height=864,format=rggb10,framerate=60/1 ! \
  tiovxisp sensor-name=imx708 dcc-isp-file=/opt/imaging/imx708/linear/dcc_viss.bin format-msb=9 \
    sink_0::dcc-2a-file=/opt/imaging/imx708/linear/dcc_2a.bin sink_0::device=/dev/v4l-imx708-subdev0 ! \
  video/x-raw,format=NV12 ! jpegenc ! multifilesink location=/tmp/imx708.jpg max-files=1'
```

240 kare bekletmemin nedeni otomatik pozlamanın oturması; son kare `/tmp/imx708.jpg` olarak kalır.

**Kendi uygulamanıza iki boyutta NV12 (benim kullandığım hat):**

```
v4l2src device=/dev/video-imx708-cam0 io-mode=dmabuf-import ! queue leaky=2 !
video/x-bayer,width=1536,height=864,framerate=60/1,format=rggb10 !
tiovxisp sensor-name=imx708 dcc-isp-file=/opt/imaging/imx708/linear/dcc_viss.bin format-msb=9
  sink_0::dcc-2a-file=/opt/imaging/imx708/linear/dcc_2a.bin sink_0::device=/dev/v4l-imx708-subdev0 !
video/x-raw,format=NV12 ! tiovxmultiscaler name=msc src_0::pool-size=8 src_1::pool-size=8
msc. ! queue ! video/x-raw,format=NV12,width=1280,height=720 ! appsink name=sink max-buffers=4 drop=true
msc. ! queue ! video/x-raw,format=NV12,width=512,height=288 ! appsink name=det max-buffers=4 drop=true
```

## 8. Renkler ters çıkarsa: kırmızı ↔ mavi

İlk denememde görüntü geldi ama **kırmızı ile mavi yer değiştirmişti**. Nedenini bulmak öğretici olduğu için anlatıyorum.

**Nasıl ölçtüm.** Sensörün kendi test desenini kullandım; böylece ışık, mercek ve beyaz dengesi devre dışı kalıyor:

```bash
SD=/dev/v4l-imx708-subdev0
# düz kırmızı
sudo v4l2-ctl -d $SD -c red_pixel_value=4095,green_red_pixel_value=0,blue_pixel_value=0,green_blue_pixel_value=0,test_pattern=2
# renk çubukları
sudo v4l2-ctl -d $SD -c test_pattern=1
# normale dön
sudo v4l2-ctl -d $SD -c test_pattern=0,red_pixel_value=4095,green_red_pixel_value=4095,blue_pixel_value=4095,green_blue_pixel_value=4095
```

| Sensörün ürettiği | Düzeltmeden önce | Düzeltmeden sonra |
|---|---|---|
| Düz kırmızı | mavi | kırmızı |
| Düz mavi | kırmızı | mavi |
| Düz yeşil | yeşil | yeşil |

**Neden.** Sürücü, çevirme (flip) kapalıyken renk süzgeci düzenini `SRGGB10` diye bildiriyor; ISP'den geçen veriye göre okuma `BGGR` düzeninde. ISP'nin renk çözme (demosaic) katsayıları düzene özel olduğu için yanlış düzende kırmızı ile mavi takas oluyor. T3'ün OV5647 notlarında aynı belirti anlatılıyor.

**Çözüm.** `sensor.conf` içinde `[mode] code=SBGGR10_1X10` yazıp ISP ayarını yeniden üretmek:

```bash
./camera-isp-sdk dcc fit-cfa imx708     # ...imx708_cfa_dcc.xml: RGGB -> BGGR
./camera-isp-sdk dcc build imx708
# build/dcc/imx708/dcc_viss.bin ve dcc_2a.bin -> kartta /opt/imaging/imx708/linear/
```

Yakalama biçimi (`format=rggb10`) aynı kalıyor, çünkü sürücünün bildirdiği o; değişen yalnızca ISP ayarı. Ekteki dosyalar bu düzeltmeyi içeriyor.

**Doğrulama.** `test_pattern=1` ile çubuklar soldan sağa şu sırada olmalı: beyaz, sarı, camgöbeği, yeşil, eflatun, kırmızı, mavi, siyah.

## 9. Sorun giderme

| Belirti | Bakılacak yer |
|---|---|
| `dmesg`'de `imx708` hiç yok | Katman `uEnv.txt`'de mi? `sudo depmod -a` yapıldı mı? `modinfo imx708` modülü buluyor mu? |
| `failed to read chip id` / I2C'de 0x1a yok | Kablo yönü, CSI0 yuvası, kablo tipi (15→22 pin) |
| `insmod: Invalid module format` | Modül başka çekirdek için derlenmiş; `modinfo imx708 \| grep vermagic` ile `uname -r` karşılaştırın |
| `VIDIOC_STREAMON returned -1 (Broken pipe)` | Kip kurulmamış; `sudo imx708-setup` çalıştırın, video biçimini `RG10` 1536×864 verin |
| Akış başlıyor, kare gelmiyor | `v4l2-ctl -d /dev/v4l-subdev1 --log-status` sonra `dmesg`: ECC/CRC hata sayaçları artıyorsa kablo ya da modül |
| `tiovxisp`: "Invalid Camera Id" / renkler bozuk | Eklenti yamalanmamış ya da `dcc-isp-file` yolu yanlış |
| Kırmızı ile mavi ters | 8. bölüm |
| Hız 30 kare/sn'de kalıyor | `vertical_blanking=946` ayarlanmamış (sürücünün varsayılanı 30 kare/sn verir); `imx708-setup` bunu yapar |

Çıplak donanım sınaması (katman yanlışken bile sensörün takılı olduğunu gösterir):

```bash
# CSI0'ın güç pinini 4 saniye aç, o sırada sensörü yokla
sudo gpioset --mode=time --sec=4 gpiochip1 15=1 &
sleep 1; sudo i2cget -y 5 0x1a 0x00 && echo "sensör yanıt veriyor"
```

(Sürücü sensörü tutuyorken bu komut "busy" der; katman yanlışken ya da sürücü yüklü değilken kullanın.)

## 10. Ne ölçüldü, ne eksik

**Ölçtüklerim** (Gemstone O1, CSI0, standart Camera Module 3, çekirdek 6.12.24-ti, Edge AI 11.0):

- Ham yakalama: 1536×864, **59,99 kare/sn**, 300 karede düşen kare yok.
- CSI alıcısında hata sayaçları sıfır.
- `tiovxisp` ile ISP: otomatik pozlama pozlama ve kazancı sürüyor; renk çubukları doğru sırada.
- ISP + `tiovxmultiscaler` ile iki çıkış (1280×720 ve 512×288) bir uygulamaya 60 kare/sn veriliyor.
- Yamalı eklentiyle H.264 çözücü + `tiovxmultiscaler` hattı eskisi gibi çalışıyor.

**Eksikler ve bilinen sınırlar:**

1. **Otomatik odak yok.** Modüldeki DW9817 odak motorunun sürücüsü T3 çekirdeğinde yok; mercek dinlenme konumunda kalıyor. Motor I2C'de 0x0c adresinde görünüyor.
2. **Renk ayarı yapılmadı.** Renk matrisi, gama ve beyaz dengesi IMX230 ayarından geliyor. Kırmızı/mavi takası düzeltildi ama renk doğruluğu ölçülmedi.
3. **Tek kip.** 1536×864, sensörün 2×2 birleştirilmiş **orta bölgesi** (yatay görüş alanı tam açının yaklaşık üçte ikisi). Tam görüş alanı için 2304×1296 (en çok 56 kare/sn) kipi sürücüde var; başka kip için `sensor.conf` ile `dcc fit-h3a` gerekir, denemedim.
4. **Yalnızca CSI0 denendi.** CSI1 katmanı üretiliyor ama çalıştırmadım.
5. **HDR ve çevirme (flip) denenmedi.** Çevirme renk düzenini değiştirir; ISP ayarının ona göre yeniden üretilmesi gerekir.
6. **Geniş açılı ve NoIR modüller denenmedi.**
7. **`camera-isp-sdk setup` bu sürücüyle çalışmıyor** (aygıt adı); `imx708-setup.sh` kullanılıyor.
8. `derle.sh` içindeki adımların her biri tek tek çalıştırılıp doğrulandı; betiğin bu derli toplu hâli baştan sona ayrıca koşturulmadı. Takıldığı bir yer olursa yazın.

## 11. Sürücüde ne değiştirdim

Kaynak: `raspberrypi/linux`, `rpi-6.12.y` dalı, `drivers/media/i2c/imx708.c` (GPL-2.0). T3'ün IMX477 uyarlamasındaki iki değişikliğin aynısı; tamamı `kaynak/port.py` içinde:

- **Gömülü veri (metadata) çıkışı kaldırıldı.** `MEDIA_BUS_FMT_SENSOR_DATA` yalnızca Raspberry Pi çekirdeğinde var; TI'ın CSI alıcısı gömülü veri paketlerini zaten veri türüne göre süzüyor.
- **Açılış gecikmesi 8 ms'den 500 ms'ye çıkarıldı.** Beslemeler aygıt ağacında tanımlı olmadığı için sürücünün "güç hazır" bilgisi yok; gecikme bütün açılışı karşılamalı.

Kip genişlikleri (4608, 2304, 1536) zaten 8'in katı olduğu için IMX477'deki kırpma değişikliği gerekmedi.

## Teşekkür

T3 Vakfı'na `camera-isp-sdk` için: sensör eklemeyi veri odaklı hâle getirdiği için bu iş birkaç saatte bitti. Sürücünün asıl sahibi Raspberry Pi ekibi.

Depo: `hazir/` (kurulmaya hazır dosyalar), `kaynak/` (kaynak ve betikler), `kur.sh` / `kaldir.sh`.
