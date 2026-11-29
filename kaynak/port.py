# Raspberry Pi imx708 surucusunu T3 Gemstone O1 (TI 6.12) cekirdegine uyarlar.
# Kullanim:  python3 port.py <rpi imx708.c> <cikti imx708.c>
#
# Yazar: Murat Ozkarabas — https://github.com/muozka/gemstone-o1-imx708
#
# Degiskenler:  m = surucu metni      u = aranan parca     r = yerine yazilan parca
#               a = kaynak dosya      t = hedef dosya
import sys

a, t = sys.argv[1], sys.argv[2]
m = open(a, "rb").read().decode("utf-8")
assert chr(13) not in m


def murat(u, r, adet=1):
    global m
    assert m.count(u) == adet, (u[:70], m.count(u))
    m = m.replace(u, r)


murat(''' */
#include <linux/unaligned.h>''', ''' *
 * Ported to the T3 Gemstone O1 (TI AM67A, linux 6.12-ti) from
 * raspberrypi/linux rpi-6.12.y, the way camera-isp-sdk ported imx477:
 *  - The embedded data (metadata) pad is removed. MEDIA_BUS_FMT_SENSOR_DATA
 *    only exists in the Raspberry Pi kernel, and the TI CSI-2 receiver
 *    drops embedded data packets anyway (its DMA contexts filter by data
 *    type).
 *  - IMX708_XCLR_MIN_DELAY_US is raised from 8ms to 500ms, as for imx477:
 *    the regulators are not described in the device tree, so the delay has
 *    to cover the whole power-up.
 * Port: Murat Ozkarabas, 2026 — https://github.com/muozka/gemstone-o1-imx708
 */
#include <linux/unaligned.h>''')

murat('''#define IMX708_EMBEDDED_LINE_WIDTH (5 * 5760)
#define IMX708_NUM_EMBEDDED_LINES 1

enum pad_types {
	IMAGE_PAD,
	METADATA_PAD,
	NUM_PADS''', '''enum pad_types {
	IMAGE_PAD,
	NUM_PADS''')

murat('''#define IMX708_XCLR_MIN_DELAY_US	8000''', '''#define IMX708_XCLR_MIN_DELAY_US	500000''')

murat('''	struct v4l2_mbus_framefmt *try_fmt_meta =
		v4l2_subdev_state_get_format(fh->state, METADATA_PAD);
''', '')

murat('''	/* Initialize try_fmt for the embedded metadata pad */
	try_fmt_meta->width = IMX708_EMBEDDED_LINE_WIDTH;
	try_fmt_meta->height = IMX708_NUM_EMBEDDED_LINES;
	try_fmt_meta->code = MEDIA_BUS_FMT_SENSOR_DATA;
	try_fmt_meta->field = V4L2_FIELD_NONE;

''', '')

murat('''	if (code->pad == IMAGE_PAD) {
		if (code->index >= (ARRAY_SIZE(codes) / 4))
			return -EINVAL;

		mutex_lock(&imx708->mutex);
		code->code = imx708_get_format_code(imx708);
		mutex_unlock(&imx708->mutex);
	} else {
		if (code->index > 0)
			return -EINVAL;

		code->code = MEDIA_BUS_FMT_SENSOR_DATA;
	}
''', '''	if (code->index >= (ARRAY_SIZE(codes) / 4))
		return -EINVAL;

	mutex_lock(&imx708->mutex);
	code->code = imx708_get_format_code(imx708);
	mutex_unlock(&imx708->mutex);
''')

murat('''	struct imx708 *imx708 = to_imx708(sd);
	u32 code;

	if (fse->pad >= NUM_PADS)
		return -EINVAL;

	if (fse->pad == IMAGE_PAD) {
		const struct imx708_mode *mode_list;
		unsigned int num_modes;

		get_mode_table(fse->code, &mode_list, &num_modes,
			       imx708->hdr_mode->val);

		if (fse->index >= num_modes)
			return -EINVAL;

		mutex_lock(&imx708->mutex);
		code = imx708_get_format_code(imx708);
		mutex_unlock(&imx708->mutex);

		if (fse->code != code)
			return -EINVAL;

		fse->min_width = mode_list[fse->index].width;
		fse->max_width = fse->min_width;
		fse->min_height = mode_list[fse->index].height;
		fse->max_height = fse->min_height;
	} else {
		if (fse->code != MEDIA_BUS_FMT_SENSOR_DATA || fse->index > 0)
			return -EINVAL;

		fse->min_width = IMX708_EMBEDDED_LINE_WIDTH;
		fse->max_width = fse->min_width;
		fse->min_height = IMX708_NUM_EMBEDDED_LINES;
		fse->max_height = fse->min_height;
	}
''', '''	struct imx708 *imx708 = to_imx708(sd);
	const struct imx708_mode *mode_list;
	unsigned int num_modes;
	u32 code;

	if (fse->pad >= NUM_PADS)
		return -EINVAL;

	get_mode_table(fse->code, &mode_list, &num_modes,
		       imx708->hdr_mode->val);

	if (fse->index >= num_modes)
		return -EINVAL;

	mutex_lock(&imx708->mutex);
	code = imx708_get_format_code(imx708);
	mutex_unlock(&imx708->mutex);

	if (fse->code != code)
		return -EINVAL;

	fse->min_width = mode_list[fse->index].width;
	fse->max_width = fse->min_width;
	fse->min_height = mode_list[fse->index].height;
	fse->max_height = fse->min_height;
''')

murat('''static void imx708_update_metadata_pad_format(struct v4l2_subdev_format *fmt)
{
	fmt->format.width = IMX708_EMBEDDED_LINE_WIDTH;
	fmt->format.height = IMX708_NUM_EMBEDDED_LINES;
	fmt->format.code = MEDIA_BUS_FMT_SENSOR_DATA;
	fmt->format.field = V4L2_FIELD_NONE;
}

''', '')

murat('''		try_fmt->code = fmt->pad == IMAGE_PAD ?
				imx708_get_format_code(imx708) :
				MEDIA_BUS_FMT_SENSOR_DATA;
		fmt->format = *try_fmt;
	} else {
		if (fmt->pad == IMAGE_PAD) {
			imx708_update_image_pad_format(imx708, imx708->mode,
						       fmt);
			fmt->format.code = imx708_get_format_code(imx708);
		} else {
			imx708_update_metadata_pad_format(fmt);
		}
	}
''', '''		try_fmt->code = imx708_get_format_code(imx708);
		fmt->format = *try_fmt;
	} else {
		imx708_update_image_pad_format(imx708, imx708->mode, fmt);
		fmt->format.code = imx708_get_format_code(imx708);
	}
''')

murat('''	struct v4l2_mbus_framefmt *framefmt;
	const struct imx708_mode *mode;
	struct imx708 *imx708 = to_imx708(sd);

	if (fmt->pad >= NUM_PADS)
		return -EINVAL;

	mutex_lock(&imx708->mutex);

	if (fmt->pad == IMAGE_PAD) {
		const struct imx708_mode *mode_list;
		unsigned int num_modes;

		/* Bayer order varies with flips */
		fmt->format.code = imx708_get_format_code(imx708);

		get_mode_table(fmt->format.code, &mode_list, &num_modes,
			       imx708->hdr_mode->val);

		mode = v4l2_find_nearest_size(mode_list,
					      num_modes,
					      width, height,
					      fmt->format.width,
					      fmt->format.height);
		imx708_update_image_pad_format(imx708, mode, fmt);
		if (fmt->which == V4L2_SUBDEV_FORMAT_TRY) {
			framefmt = v4l2_subdev_state_get_format(sd_state,
							      fmt->pad);
			*framefmt = fmt->format;
		} else {
			imx708->mode = mode;
			imx708_set_framing_limits(imx708);
		}
	} else {
		if (fmt->which == V4L2_SUBDEV_FORMAT_TRY) {
			framefmt = v4l2_subdev_state_get_format(sd_state,
							      fmt->pad);
			*framefmt = fmt->format;
		} else {
			/* Only one embedded data mode is supported */
			imx708_update_metadata_pad_format(fmt);
		}
	}
''', '''	struct v4l2_mbus_framefmt *framefmt;
	const struct imx708_mode *mode;
	const struct imx708_mode *mode_list;
	unsigned int num_modes;
	struct imx708 *imx708 = to_imx708(sd);

	if (fmt->pad >= NUM_PADS)
		return -EINVAL;

	mutex_lock(&imx708->mutex);

	/* Bayer order varies with flips */
	fmt->format.code = imx708_get_format_code(imx708);

	get_mode_table(fmt->format.code, &mode_list, &num_modes,
		       imx708->hdr_mode->val);

	mode = v4l2_find_nearest_size(mode_list, num_modes, width, height,
				      fmt->format.width, fmt->format.height);
	imx708_update_image_pad_format(imx708, mode, fmt);
	if (fmt->which == V4L2_SUBDEV_FORMAT_TRY) {
		framefmt = v4l2_subdev_state_get_format(sd_state, fmt->pad);
		*framefmt = fmt->format;
	} else {
		imx708->mode = mode;
		imx708_set_framing_limits(imx708);
	}
''')

murat('''	imx708->pad[METADATA_PAD].flags = MEDIA_PAD_FL_SOURCE;
''', '')

for ozkarabas in ("METADATA_PAD", "SENSOR_DATA", "EMBEDDED_LINE", "try_fmt_meta"):
    assert ozkarabas not in m.split("#include <linux/unaligned.h>", 1)[1], ozkarabas
open(t, "wb").write(m.encode("utf-8"))
print("tamam", len(m.splitlines()))
