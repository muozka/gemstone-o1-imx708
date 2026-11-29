# Sony IMX708 (Raspberry Pi Camera Module 3)

Status: run on a T3 Gemstone O1 (CSI0, standard module, kernel 6.12.24-ti, Edge AI 11.0, 2026-11-29); community port, not tuned.

## Driver

`driver/imx708.c` is the Raspberry Pi kernel driver (rpi-6.12.y) with two changes, as for imx477:

- The embedded data pad is removed (`MEDIA_BUS_FMT_SENSOR_DATA` does not exist in the TI kernel).
- `IMX708_XCLR_MIN_DELAY_US` is raised from 8 ms to 500 ms.

The driver names its entity `imx708` (`imx708_wide`, `imx708_noir`), not `imx708 <bus>-<addr>`, so `camera-isp-sdk setup` does not find it; set the mode with media-ctl (see `imx708-setup.sh`).

## Measured

- RAW capture 1536x864 at 59.99 fps (`vertical_blanking=946`), no dropped frames, no CSI-2 errors.
- Through `tiovxisp`: AE drives exposure and gain; colour bars in the standard order.

## Bayer order

The driver reports `SRGGB10_1X10` without flips, but with RGGB demosaic coefficients the sensor's solid colour test pattern comes out with red and blue swapped. `[mode] code` is therefore `SBGGR10_1X10` and the CFA coefficients are BGGR (`camera-isp-sdk dcc fit-cfa imx708`). The capture caps stay `rggb10`.

## Not done

- Lens actuator (DW9817 at 0x0c): no driver in the T3 kernel, the lens stays at rest.
- Colour matrix, gamma and AWB tuning are imx230's.
- Only the 1536x864 mode, only CSI0, no HDR, no flips, standard module only.
