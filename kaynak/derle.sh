#!/usr/bin/env bash
# Raspberry Pi Camera Module 3 (IMX708) icin T3 Gemstone O1 kurulum paketini uretir.
# Ubuntu 22.04 (x86_64; WSL de olur) uzerinde calisir:  sudo ./derle.sh
#
# Gerekenler (bu betigin yanindaki dosyalar):
#   sensors/imx708/   surucu, sensor tanimi, aygit agaci parcasi, ISP ayar kaynaklari
#   config.gz         KARTINIZDAN alinmis cekirdek yapilandirmasi:  scp kart:/proc/config.gz .
#
# Degistirilebilir degiskenler:
#   KREV  cekirdek kaynagi commit'i (karttaki cekirdegin derlendigi commit)
#   KREL  karttaki `uname -r` ciktisi
#   WORK  calisma klasoru
# Yazar: Murat Ozkarabas — https://github.com/muozka/gemstone-o1-imx708
set -Eeuo pipefail

KIT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORK="${WORK:-$HOME/gemstone-imx708}"
KREV="${KREV:-53c028f880c20d76b8f313e1b55a094bcfc8deec}"
KREL="${KREL:-6.12.24-ti}"
SDKREV="13dda8f4536300c9fce5b9c050250b694257348e"
MK="make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-"

[[ -f "$KIT/config.gz" ]] || { echo "HATA: $KIT/config.gz yok. Kartta: scp kart:/proc/config.gz ."; exit 1; }
mkdir -p "$WORK"

echo "== 1/6 derleme araclari"
apt-get install -y gcc-aarch64-linux-gnu flex bison bc libssl-dev libelf-dev make git kmod xz-utils device-tree-compiler python3 cpp

echo "== 2/6 T3 camera-isp-sdk ($SDKREV)"
SDK="$WORK/camera-isp-sdk"
if [[ ! -d "$SDK/.git" ]]; then
	git -c core.autocrlf=false clone https://github.com/t3gemstone/camera-isp-sdk.git "$SDK"
fi
git -C "$SDK" checkout -q "$SDKREV"
rm -rf "$SDK/sensors/imx708"
cp -r "$KIT/sensors/imx708" "$SDK/sensors/imx708"

echo "== 3/6 T3 cekirdek kaynagi ($KREV)"
K="$WORK/linux"
if [[ ! -f "$K/Makefile" ]]; then
	mkdir -p "$K"
	git -C "$K" init -q
	git -C "$K" fetch --depth 1 https://github.com/t3gemstone/linux.git "$KREV"
	git -C "$K" checkout -q FETCH_HEAD
fi
cd "$K"
zcat "$KIT/config.gz" > .config
touch .scmversion
LV=""
$MK olddefconfig >/dev/null
REL="$($MK -s kernelrelease)"
if [[ "$REL" != "$KREL" && "$REL-ti" == "$KREL" ]]; then
	LV="LOCALVERSION=-ti"
	REL="$($MK $LV -s kernelrelease)"
fi
echo "cekirdek surumu: $REL (kartta beklenen: $KREL)"
[[ "$REL" == "$KREL" ]] || { echo "HATA: surum uyusmuyor; KREV ve KREL degerlerini kartiniza gore verin"; exit 1; }
$MK $LV -j"$(nproc)" modules_prepare

echo "== 4/6 surucu modulu"
cd "$SDK"
./camera-isp-sdk validate imx708
make -C "$K" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- $LV KBUILD_MODPOST_WARN=1 M="$SDK/sensors/imx708/driver" modules
modinfo "$SDK/sensors/imx708/driver/imx708.ko" | grep -E "vermagic|alias"

echo "== 5/6 ISP ayar dosyalari ve aygit agaci katmanlari"
./camera-isp-sdk dcc fetch-tools
./camera-isp-sdk dcc build imx708
./camera-isp-sdk overlay build imx708

echo "== 6/6 paket"
./camera-isp-sdk package imx708
cp build/camera-isp-sdk-*.tar.gz "$KIT/"
ls -la "$KIT"/camera-isp-sdk-*.tar.gz
tar -tzf "$KIT"/camera-isp-sdk-*.tar.gz | grep -E "imx708|\.ko"
echo "TAMAM"
