/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Linux 7.x removed clk_ops.round_rate and the divider_*round_rate()
 * helpers. These keep the 6.18 behaviour of the Qualcomm vendor clock
 * drivers on top of determine_rate.
 */
#ifndef _LINUX_CLK_ROUND_COMPAT_H
#define _LINUX_CLK_ROUND_COMPAT_H

#include <linux/clk-provider.h>

static inline long divider_round_rate(struct clk_hw *hw, unsigned long rate,
				      unsigned long *prate,
				      const struct clk_div_table *table,
				      u8 width, unsigned long flags)
{
	struct clk_rate_request req;
	int ret;

	clk_hw_init_rate_request(hw, &req, rate);
	req.best_parent_rate = *prate;
	req.best_parent_hw = clk_hw_get_parent(hw);

	ret = divider_determine_rate(hw, &req, table, width, flags);
	if (ret)
		return ret;

	*prate = req.best_parent_rate;
	return req.rate;
}

static inline long divider_ro_round_rate(struct clk_hw *hw, unsigned long rate,
					 unsigned long *prate,
					 const struct clk_div_table *table,
					 u8 width, unsigned long flags,
					 unsigned int val)
{
	struct clk_rate_request req;
	int ret;

	clk_hw_init_rate_request(hw, &req, rate);
	req.best_parent_rate = *prate;
	req.best_parent_hw = clk_hw_get_parent(hw);

	ret = divider_ro_determine_rate(hw, &req, table, width, flags, val);
	if (ret)
		return ret;

	*prate = req.best_parent_rate;
	return req.rate;
}

/* Wrap an old round_rate callback "fn" as fn##_determine. */
#define CLK_ROUND_RATE_TO_DETERMINE(fn)					\
static int fn##_determine(struct clk_hw *hw, struct clk_rate_request *req)\
{									\
	long rate = fn(hw, req->rate, &req->best_parent_rate);		\
									\
	if (rate < 0)							\
		return rate;						\
	req->rate = rate;						\
	return 0;							\
}

#endif
