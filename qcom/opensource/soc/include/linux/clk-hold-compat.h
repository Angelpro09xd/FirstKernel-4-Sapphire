/* SPDX-License-Identifier: GPL-2.0 */
/*
 * ACK 6.18 kept boot clocks on until the provider called clk_sync_state()
 * (CLK_DONT_HOLD_STATE opted a clock out). ACK 7.3 dropped that, so clocks
 * are never held and both are no-ops.
 */
#ifndef _LINUX_CLK_HOLD_COMPAT_H
#define _LINUX_CLK_HOLD_COMPAT_H

#ifndef CLK_DONT_HOLD_STATE
#define CLK_DONT_HOLD_STATE	0
#endif

struct device;
static inline void clk_sync_state(struct device *dev) { }

#endif
