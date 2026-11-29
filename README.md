# Raspberry Pi Camera Module 3 (IMX708) — T3 Gemstone O1

Raspberry Pi Camera Module 3'ü (Sony IMX708) **T3 Gemstone O1** üzerinde donanım ISP'siyle (TI VPAC, `tiovxisp`) çalıştırır: 1536×864, **60 kare/sn**.

Bu sensör T3'ün desteklenen kameralar listesinde yok; sürücüsü ana Linux ve TI çekirdeklerinde bulunmuyor. Bu depo, Raspberry Pi çekirdeğindeki sürücünün TI çekirdeğine uyarlanmış hâlini ve [T3 `camera-isp-sdk`](https://github.com/t3gemstone/camera-isp-sdk) için sensör tanımını içerir.

> Topluluk çalışmasıdır; T3 Vakfı'nın ya da Raspberry Pi'nin resmî desteği değildir. Kendi sorumluluğunuzda kullanın.

![Camera Module 3'ten Gemstone O1 üzerinde alınan kare](belgeler/canli-goruntu.jpg)

*Gemstone O1 üzerinde Camera Module 3'ten alınan kare: 1536×864, `tiovxisp` (donanım ISP'si) çıkışı, işlem görmemiş. Otomatik odak olmadığı için yakın nesnelerde görüntü yumuşaktır.*

![Sensörün renk çubuğu test deseni, ISP çıkışı](belgeler/renk-cubuklari.jpg)

*Sensörün kendi renk çubuğu test deseni (`test_pattern=1`), kokpit yayınından: renk sırası doğru.*

## Hızlı kurulum

**Gerekenler:** T3 Ubuntu 22.04 imajı, TI Edge AI SDK 11.0, çekirdek `6.12.24-ti` (`uname -r`), internet bağlantısı; kamera **CSI0** yuvasında (Ethernet soketine uzak olan), 15→22 pin kabloyla, **kart kapalıyken** takılmış.

Kartta:

```bash
git clone https://github.com/muozka/gemstone-o1-imx708.git
cd gemstone-o1-imx708
sudo ./kur.sh
sudo reboot
```

Açıldıktan sonra:

```bash
sudo dmesg | grep imx708
# imx708 5-001a: camera module ID 0x0301

v4l2-ctl -d /dev/video-imx708-cam0 --set-fmt-video=width=1536,height=864,pixelformat=RG10
v4l2-ctl -d /dev/video-imx708-cam0 --stream-mmap --stream-count=300
# <<<<<<<<<<<<<<<< 59.99 fps
```

ISP'den geçmiş bir fotoğraf (`/tmp/imx708.jpg`):

```bash
sudo bash -c 'source /opt/t3-edgeai-env; gst-launch-1.0 -e \
  v4l2src device=/dev/video-imx708-cam0 io-mode=dmabuf-import num-buffers=240 ! queue leaky=2 ! \
  video/x-bayer,width=1536,height=864,format=rggb10,framerate=60/1 ! \
  tiovxisp sensor-name=imx708 dcc-isp-file=/opt/imaging/imx708/linear/dcc_viss.bin format-msb=9 \
    sink_0::dcc-2a-file=/opt/imaging/imx708/linear/dcc_2a.bin sink_0::device=/dev/v4l-imx708-subdev0 ! \
  video/x-raw,format=NV12 ! jpegenc ! multifilesink location=/tmp/imx708.jpg max-files=1'
```

## `kur.sh` ne yapar

| Adım | Yapılan | Geri alma |
|---|---|---|
| 1 | `imx708.ko` sürücüsünü, aygıt ağacı katmanlarını, ISP ayar dosyalarını ve `camera-isp-sdk` aracını kurar | `kaldir.sh` |
| 2 | `/boot/uEnv.txt` içinde CSI0 kamera katmanını `…-csi0-imx708.dtbo` yapar | yedek: `/boot/uEnv.txt.imx708-oncesi` |
| 3 | Her açılışta kipi kuran `imx708-setup` servisini ekler (1536×864, 60 kare/sn; `/dev/video-imx708-cam0`, `/dev/v4l-imx708-subdev0`) | `kaldir.sh` |
| 4 | TI `tiovxisp` eklentisini T3'ün yamasıyla **kartta derler** (5–10 dk; TI kaynağını GitHub'dan indirir) | özgün eklenti yedeklenir; `build.sh --restore` |

Seçenekler: `--eklentisiz` (4. adımı atlar; yalnızca ham görüntü alırsınız), `--csi1` (CSI1 yuvası; **denenmedi**).

Betik yeniden çalıştırılabilir; yapılmış adımları atlar. Çekirdek sürümü `6.12.24-ti` değilse durur.

**Dikkat:** 4. adım, `tiovx` eklentisini kullanan çalışan bir uygulamanız varsa onu çökertebilir; önce durdurun.

## Başka çekirdek sürümü

Hazır modül yalnızca `6.12.24-ti` içindir. Başka sürüm için x86 Ubuntu 22.04'te (WSL olur) kaynaktan derleyin:

```bash
scp kullanici@kart:/proc/config.gz kaynak/config.gz
cd kaynak
sudo KREV=<karttaki çekirdeğin commit'i> KREL=<kartta uname -r> ./derle.sh
```

Çıkan `camera-isp-sdk-*.tar.gz` dosyasını `hazir/` içindekinin yerine koyup `kur.sh` içindeki `KREL` değerini güncelleyin. Ayrıntı: [belgeler/REHBER.md](belgeler/REHBER.md).

## Ne ölçüldü

T3 Gemstone O1, CSI0, standart Camera Module 3, çekirdek 6.12.24-ti, Edge AI 11.0 (2026-11-29):

- Ham yakalama 1536×864, **59,99 kare/sn**, 300 karede düşen kare yok; CSI alıcısında hata yok.
- `tiovxisp`: otomatik pozlama çalışıyor; renk çubukları doğru sırada.
- ISP + `tiovxmultiscaler` ile iki çıkış (1280×720 ve 512×288) bir uygulamaya 60 kare/sn.

## Bilinen sınırlar

- **Otomatik odak yok** (DW9817 odak motorunun sürücüsü T3 çekirdeğinde yok; mercek dinlenme konumunda).
- **Renk ayarı yapılmadı** (renk matrisi, gama, beyaz dengesi IMX230 ayarından).
- Tek kip: 1536×864, sensörün orta bölgesi (tam görüş alanının yaklaşık üçte ikisi).
- Yalnızca CSI0 ve standart modül denendi; HDR, çevirme (flip), geniş açı ve NoIR denenmedi.
- `camera-isp-sdk setup imx708` bu sürücüyle çalışmaz (aygıt adı farkı); yerine `imx708-setup` kullanılır.
- `kur.sh` bu depodan klonlanıp kurulu bir kartta çalıştırılarak sınandı; hiç kurulmamış bir kartta baştan sona koşturulmadı. `kaynak/derle.sh` adımları tek tek doğrulandı, betik bütün olarak koşturulmadı. Sorun yaşarsanız konu (issue) açın.

## Belgeler

- [belgeler/REHBER.md](belgeler/REHBER.md): adım adım anlatım, renk sorununun bulunuşu ve çözümü, sorun giderme tablosu.
- [kaynak/sensors/imx708/README.md](kaynak/sensors/imx708/README.md): sürücü değişiklikleri ve ölçümler (İngilizce).

## Kaldırma

```bash
sudo ./kaldir.sh
sudo reboot
```

## Lisans ve kaynaklar

- `kaynak/sensors/imx708/driver/imx708.c`: Raspberry Pi çekirdeğinden (`raspberrypi/linux`, `rpi-6.12.y`), **GPL-2.0**; değişiklikler `kaynak/port.py` içinde.
- `kaynak/sensors/imx708/overlay.dtsi`: GPL-2.0.
- ISP ayar kaynakları (`dcc/`): T3 `camera-isp-sdk`'nın IMX230 ayarından türetildi; o da TI ayar dosyalarından türemiştir (bkz. SDK'nın `THIRD_PARTY_NOTICES.md` dosyası).
- `hazir/camera-isp-sdk-*.tar.gz`: T3 `camera-isp-sdk` (commit `13dda8f`, Apache-2.0 / GPL-2.0) ile üretilmiş paket; içinde T3'ün aracı ve eklenti yaması bulunur.
- Bu depodaki betikler ve belgeler: Apache-2.0. Uyarlama, betikler ve rehber: **Murat Ozkarabas**.

Teşekkür: sensör eklemeyi veri odaklı hâle getiren `camera-isp-sdk` için T3 Vakfı'na, sürücü için Raspberry Pi ekibine.
