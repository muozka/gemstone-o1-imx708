#!/bin/sh
# IMX708 kipini (1536x864, 60 kare/sn) kurar ve sabit /dev adlari olusturur.
# Her acilistan sonra bir kez calistirilir:  sudo imx708-setup
#
# Yazar: Murat Ozkarabas — https://github.com/muozka/gemstone-o1-imx708
#
# Degiskenler:  m = medya aygiti      u = sensor alt aygiti (v4l-subdevN)
#               r = CSI-2 koprusu     a = TI CSI-2 alicisi
#               t = kip (medya veri yolu bicimi)
m=/dev/media0
u=$(grep -l "^imx708" /sys/class/video4linux/v4l-subdev*/name 2>/dev/null | head -1 | cut -d/ -f5)
[ -n "$u" ] || { echo "imx708-setup: sensor bulunamadi (katman /boot/uEnv.txt icinde mi, surucu yuklu mu?)"; exit 1; }
r=$(media-ctl -d $m -p | sed -n 's/^- entity [0-9]*: \(cdns_csi2rx[^ ]*\) .*/\1/p' | head -1)
a=$(media-ctl -d $m -p | sed -n 's/^- entity [0-9]*: \([0-9a-f]*\.ticsi2rx\) (.*/\1/p' | head -1)
t="[fmt:SRGGB10_1X10/1536x864 field:none]"
for murat in "$(cat /sys/class/video4linux/$u/name)" "$r" "$a"; do media-ctl -d $m --set-v4l2 "\"$murat\":0 $t" || exit 1; done
v4l2-ctl -d /dev/$u --set-ctrl=vertical_blanking=946 || exit 1
ozkarabas=$(grep -l "ticsi2rx context 0" /sys/class/video4linux/video*/name | head -1 | cut -d/ -f5)
ln -snf /dev/$ozkarabas /dev/video-imx708-cam0
ln -snf /dev/$u /dev/v4l-imx708-subdev0
echo "imx708-setup: 1536x864 60 kare/sn -> /dev/video-imx708-cam0 (/dev/$ozkarabas), /dev/v4l-imx708-subdev0 (/dev/$u)"
