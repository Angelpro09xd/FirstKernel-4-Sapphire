/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Force-included into the techpacks and sapphire modules: what 7.x dropped
 * from the headers they include. Keep it light: anything that pulls in
 * printk.h here would define pr_fmt before the drivers do.
 */
#ifndef _SAPPHIRE_K73_COMPAT_H
#define _SAPPHIRE_K73_COMPAT_H

/* hex2bin() and friends left kernel.h */
#include <linux/hex.h>

/* alarm_start_relative() was folded into alarm_start_timer() */
#define alarm_start_relative(alarm, start) alarm_start_timer(alarm, start, true)

/* ASoC aliases 7.x removed (6.18 soc.h, soc-component.h, soc-dapm.h) */
#define snd_soc_component_get_dapm		snd_soc_component_to_dapm
#define snd_soc_kcontrol_component(kcontrol) \
	((struct snd_soc_component *)snd_kcontrol_chip(kcontrol))
#define snd_soc_component_force_bias_level(c, l) \
	snd_soc_dapm_force_bias_level(snd_soc_component_to_dapm(c), l)
#define snd_soc_component_get_bias_level(c) \
	snd_soc_dapm_get_bias_level(snd_soc_component_to_dapm(c))
#define snd_soc_component_init_bias_level(c, l) \
	snd_soc_dapm_init_bias_level(snd_soc_component_to_dapm(c), l)
#define snd_soc_dapm_kcontrol_widget		snd_soc_dapm_kcontrol_to_widget
#define snd_soc_dapm_kcontrol_dapm		snd_soc_dapm_kcontrol_to_dapm
#define dapm_kcontrol_get_value			snd_soc_dapm_kcontrol_get_value
#define snd_soc_dapm_kcontrol_component		snd_soc_dapm_kcontrol_to_component
#define snd_soc_dapm_nc_pin			snd_soc_dapm_disable_pin
#define snd_soc_dapm_nc_pin_unlocked		snd_soc_dapm_disable_pin_unlocked

#endif
