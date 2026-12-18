# SPDX-License-Identifier: GPL-2.0
# LineageOS inline kernel build: last TARGET_KERNEL_EXT_MODULES entry, keeps
# one copy of every module (see build/finalize.py and build/modules.map).
MODROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../..)

.PHONY: all modules clean modules_install
all modules clean:
	@:

modules_install:
	python3 $(MODROOT)/build/finalize.py $(INSTALL_MOD_PATH) $(MODROOT)/build/modules.map
