#!/usr/bin/env bash
# kur.sh ile yapilanlari geri alir. Kartta:  sudo ./kaldir.sh
# Yazar: Murat Ozkarabas — https://github.com/muozka/gemstone-o1-imx708
set -Eeuo pipefail
[[ "$(id -u)" -eq 0 ]] || { echo "root olarak calistirin"; exit 1; }
u=/boot/uEnv.txt
systemctl disable --now imx708-setup.service 2>/dev/null || true
rm -f /etc/systemd/system/imx708-setup.service /usr/local/bin/imx708-setup
systemctl daemon-reload
if [[ -f "$u.imx708-oncesi" ]]; then
	cp "$u.imx708-oncesi" "$u"
	echo "$u yedekten geri alindi"
else
	echo "UYARI: $u.imx708-oncesi yok; imx708 katmanini $u icinden elle cikarin"
fi
if [[ -x /usr/share/camera-isp-sdk/gst/build.sh ]]; then
	bash -c 'source /opt/t3-edgeai-env >/dev/null 2>&1; /usr/share/camera-isp-sdk/gst/build.sh --restore' || echo "eklenti yedegi yok, dokunulmadi"
fi
rm -f /lib/modules/"$(uname -r)"/updates/imx708.ko /boot/overlays/k3-am67a-t3-gem-o1-csi?-imx708.dtbo
rm -rf /opt/imaging/imx708 /usr/share/camera-isp-sdk/sensors/imx708
depmod -a
echo "Kaldirildi. Yeniden baslatin:  sudo reboot"
