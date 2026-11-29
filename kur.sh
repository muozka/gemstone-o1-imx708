#!/usr/bin/env bash
# Raspberry Pi Camera Module 3 (IMX708) - T3 Gemstone O1 kurulumu.
# Kartta calistirin:  sudo ./kur.sh            (kamera CSI0'da: Ethernet'e uzak yuva)
#                     sudo ./kur.sh --csi1     (CSI1 icin; denenmedi)
#                     sudo ./kur.sh --eklentisiz (tiovxisp yamasini atla)
# Yazar: Murat Ozkarabas — https://github.com/muozka/gemstone-o1-imx708
#
# Degiskenler:  m = bu deponun klasoru     u = acilis ayar dosyasi (uEnv.txt)
#               r = cekirdek surumu        a = kamera yuvasi (csi0 / csi1)
#               t = aygit agaci katmani
set -Eeuo pipefail

m="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
a=csi0
PLUGIN=1
for secenek in "$@"; do
	case "$secenek" in
	--csi1) a=csi1 ;;
	--eklentisiz) PLUGIN=0 ;;
	*) echo "bilinmeyen secenek: $secenek"; exit 1 ;;
	esac
done
r=6.12.24-ti
t="k3-am67a-t3-gem-o1-$a-imx708.dtbo"
u=/boot/uEnv.txt
die() { echo "HATA: $*" >&2; exit 1; }

[[ "$(id -u)" -eq 0 ]] || die "root olarak calistirin: sudo ./kur.sh"
[[ "$(uname -m)" == "aarch64" ]] || die "bu betik kartta calisir"
[[ "$(uname -r)" == "$r" ]] || die "cekirdek $(uname -r); hazir modul $r icin. kaynak/derle.sh ile kendi cekirdeginiz icin derleyin (README)"
[[ -f "$u" ]] || die "$u yok"
grep -q "edgeai-apps.dtbo" "$u" || echo "UYARI: $u icinde k3-am67a-t3-gem-o1-edgeai-apps.dtbo yok; tiovxisp onsuz calismaz"

echo "== 1/5 surucu, katmanlar, ISP ayari"
tar -C / --no-same-owner --skip-old-files -xzf "$m"/hazir/camera-isp-sdk-*.tar.gz
install -m 644 "$m"/hazir/dcc/dcc_viss.bin "$m"/hazir/dcc/dcc_2a.bin /opt/imaging/imx708/linear/
depmod -a
modinfo imx708 | grep -q "vermagic: *$r " || die "imx708 modulu bu cekirdekle uyusmuyor"
[[ -f "/boot/overlays/$t" ]] || die "/boot/overlays/$t yok"

echo "== 2/5 acilis katmani ($t)"
if grep -q "$t" "$u"; then
	echo "zaten etkin"
else
	cp "$u" "$u.imx708-oncesi"
	OLD="$(grep -oE "k3-am67a-t3-gem-o1-$a-[a-z0-9-]+\.dtbo" "$u" | head -1 || true)"
	if [[ -n "$OLD" ]]; then
		sed -i "s/$OLD/$t/" "$u"
		echo "$OLD -> $t (yedek: $u.imx708-oncesi)"
	else
		grep -q "^overlays=" "$u" || die "$u icinde overlays= satiri yok; $t katmanini elle ekleyin"
		sed -i "s/^overlays=\(.*\)$/overlays=\1 $t/" "$u"
		echo "$t eklendi (yedek: $u.imx708-oncesi)"
	fi
	grep -q "$t" "$u" || die "$u guncellenemedi"
fi

echo "== 3/5 kip kurulum betigi ve servisi"
install -m 755 "$m/imx708-setup.sh" /usr/local/bin/imx708-setup
install -m 644 "$m/imx708-setup.service" /etc/systemd/system/imx708-setup.service
systemctl daemon-reload
systemctl enable imx708-setup.service >/dev/null

echo "== 4/5 tiovxisp eklentisi (T3 camera-isp-sdk yamasi)"
PLUGINFILE="$(bash -c 'source /opt/t3-edgeai-env >/dev/null 2>&1; gst-inspect-1.0 tiovxisp 2>/dev/null' | awk '/^  Filename/ { print $2 }' || true)"
if [[ "$PLUGIN" -eq 0 ]]; then
	echo "atlandi (--eklentisiz)"
elif [[ -n "$PLUGINFILE" && -f "$PLUGINFILE.camera-isp-sdk-sha256" ]]; then
	echo "zaten yamali: $PLUGINFILE"
else
	[[ -f /opt/t3-edgeai-env ]] || die "/opt/t3-edgeai-env yok (TI Edge AI ortami kurulu degil)"
	echo "UYARI: tiovx eklentisini kullanan uygulamalariniz varsa once durdurun. 10 sn icinde Ctrl+C ile vazgecebilirsiniz."
	sleep 10
	apt-get install -y git meson ninja-build
	bash -c 'source /opt/t3-edgeai-env; /usr/share/camera-isp-sdk/gst/build.sh'
fi

echo "== 5/5 bitti"
if [[ -d /sys/bus/i2c/drivers/imx708 ]] && ls /sys/bus/i2c/drivers/imx708 | grep -q "001a"; then
	/usr/local/bin/imx708-setup || true
	echo "Kamera hazir. Deneme:  v4l2-ctl -d /dev/video-imx708-cam0 --stream-mmap --stream-count=300"
else
	echo "Simdi yeniden baslatin:  sudo reboot"
	echo "Acilinca:  sudo dmesg | grep imx708   ve   v4l2-ctl -d /dev/video-imx708-cam0 --stream-mmap --stream-count=300"
fi
