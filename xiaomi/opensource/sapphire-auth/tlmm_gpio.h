/* SPDX-License-Identifier: GPL-2.0 */
/*
 * The stock drivers hard-coded global GPIO numbers (464 = TLMM gpio66 on 5.15).
 * The global numbering is dynamic and differs on newer kernels, so look the
 * pin up by its hardware number on the TLMM gpiochip instead.
 */
#ifndef _SAPPHIRE_TLMM_GPIO_H
#define _SAPPHIRE_TLMM_GPIO_H
#include <linux/err.h>
#include <linux/gpio/consumer.h>
#include <linux/gpio/driver.h>

#define SAPPHIRE_TLMM_LABEL "400000.pinctrl"

static inline struct gpio_desc *tlmm_gpio_desc(unsigned int hwnum)
{
	struct gpio_device *gdev = gpio_device_find_by_label(SAPPHIRE_TLMM_LABEL);
	struct gpio_desc *desc;

	if (!gdev)
		return NULL;
	desc = gpio_device_get_desc(gdev, hwnum);
	gpio_device_put(gdev);
	return IS_ERR(desc) ? NULL : desc;
}
#endif
