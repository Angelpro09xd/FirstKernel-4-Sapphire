# SPDX-License-Identifier: GPL-2.0
#
# Build rules of the sapphire 6.18 external modules for the LineageOS inline
# kernel build. For every TARGET_KERNEL_EXT_MODULES entry, kernel.mk runs
#   make -C <entry> KERNEL_SRC=<kernel> O=<kernel out>                 (build)
#   make -C <entry> KERNEL_SRC=<kernel> O=<kernel out> modules_install (install)
# Each entry has a GNUmakefile (read by make before the Kbuild-side Makefile)
# that sets SAPPHIRE_MOD and includes this file.
#
# The entries are built in this order, each one against the Module.symvers
# of the ones before it:
#   soc, tapas-extra, adsprpc, the Qualcomm techpacks, the sapphire modules,
#   then build/finalize, which keeps one copy of every module (see modules.map).

MODROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
KDIR    := $(abspath $(KERNEL_SRC))
SELF    := $(CURDIR)
SOC     := $(MODROOT)/qcom/opensource/soc
TP      := $(MODROOT)/qcom/opensource
XM      := $(MODROOT)/xiaomi/opensource
TPCONF  := $(MODROOT)/build/tp-autoconf.h
K73CONF := $(MODROOT)/build/k73-compat.h

KMAKE = $(MAKE) -C $(KDIR) M=$(SELF) ARCH=arm64 LLVM=1 LLVM_IAS=1

# Techpacks: config symbols the SM6225 build does not have
TP_UFLAGS := -UCONFIG_QCOM_DCVS -UCONFIG_QCOM_DCVS_MODULE -UCONFIG_QCOM_CX_IPEAK \
	-UCONFIG_QCOM_CX_IPEAK_MODULE -UCONFIG_QSEECOM_PROXY -UCONFIG_QSEECOM_PROXY_MODULE \
	-UCONFIG_QCOM_VA_MINIDUMP -UCONFIG_QCOM_VA_MINIDUMP_MODULE -UCONFIG_QCOM_LLCC \
	-UCONFIG_QCOM_LLCC_MODULE -UCONFIG_QCOM_COMMAND_DB -UCONFIG_QCOM_COMMAND_DB_MODULE \
	-UCONFIG_MSM_PERFORMANCE -UCONFIG_MSM_PERFORMANCE_MODULE \
	-UCONFIG_QCOM_PANEL_EVENT_NOTIFIER -UOPLUS_FEATURE_DISPLAY -UCONFIG_OPLUS_FEATURE_DISPLAY \
	-UOPLUS_ARCH_EXTENDS -UCONFIG_OPLUS_ARCH_EXTENDS -UOPLUS_FEATURE_CAMERA_COMMON \
	-UCONFIG_OPLUS_FEATURE_CAMERA_COMMON -UCONFIG_SPECTRA_OPLUS \
	-Werror=incompatible-function-pointer-types

MMINC := $(TP)/synx-kernel/msm/synx $(TP)/synx-kernel/include $(TP)/synx-kernel/include/uapi \
	$(TP)/synx-kernel/include/uapi/synx/media $(TP)/mm-drivers/hw_fence/include \
	$(TP)/mm-drivers/hfi_core/inc $(TP)/mm-drivers/msm_ext_display/include \
	$(TP)/mm-drivers/sync_fence/include $(TP)/securemsm-kernel/hdcp \
	$(TP)/securemsm-kernel/include $(TP)/securemsm-kernel/include/linux $(TP)/dsp-kernel/include
RMINC := $(SELF)/include $(SELF)/include/uapi/linux $(TP)/datarmnet/core $(TP)/datarmnet-ext/mem \
	$(TP)/datarmnet-ext/mem/include $(TP)/datarmnet-ext/mem/include/uapi/linux \
	$(TP)/dataipa/drivers/platform/msm/include $(TP)/dataipa/drivers/platform/msm/include/uapi
SMINC := $(TP)/securemsm-kernel/include $(TP)/securemsm-kernel/include/linux

# Techpacks in build order: name:directory
TECHPACKS := touch:touch-drivers securemsm:securemsm-kernel rmnet_core:datarmnet/core \
	rmnet_wlan:datarmnet-ext/wlan mmrm:mmrm-driver display:display-drivers \
	graphics:graphics-kernel camera:camera-kernel video:video-driver audio:audio-kernel \
	wlan_platform:wlan/platform bt:bt-kernel wlan:wlan/qcacld-3.0
tp_dir     = $(TP)/$(word 2,$(subst :, ,$(filter $(1):%,$(TECHPACKS))))
tp_names   = $(foreach t,$(TECHPACKS),$(word 1,$(subst :, ,$(t))))
tp_before  = $(wordlist 1,$(words $(1)),$(filter-out $(lastword $(1)),$(1)))
tp_symvers = $(wildcard $(foreach n,$(1),$(call tp_dir,$(n))/Module.symvers))
# Module.symvers of soc and of the techpacks built before $(1)
tp_prev    = $(SOC)/Module.symvers $(call tp_symvers,$(call tp_upto,$(1),$(tp_names)))
tp_upto    = $(if $(filter $(1),$(firstword $(2))),,$(firstword $(2)) $(call tp_upto,$(1),$(wordlist 2,999,$(2))))
# Module.symvers of soc and of every techpack but $(1)
tp_except  = $(SOC)/Module.symvers $(call tp_symvers,$(filter-out $(1),$(tp_names)))

incs = $(foreach i,$(1),-I$(i))

TP_COMMON = KERNEL_SRC=$(KDIR) KERNEL_ROOT=$(KDIR) CONFIG_ARCH_KHAJE=y \
	KBUILD_EXTRA_SYMBOLS="$(call tp_prev,$(SAPPHIRE_MOD))" \
	NOSTDINC_FLAGS="-nostdinc -I$(SOC)/include -I$(SOC)/include/uapi $(call incs,$(TP_INCS))" \
	KCFLAGS="-include $(K73CONF) -Wno-error -include $(TPCONF) $(TP_UFLAGS) $(TP_DEFS)"

ifeq ($(SAPPHIRE_MOD),soc)
ARGS = NOSTDINC_FLAGS="-nostdinc -I$(SOC)/include -I$(SOC)/include/uapi -I$(SOC)/arch/arm64/include" \
	KCFLAGS="-Wno-error -Werror=incompatible-function-pointer-types -include $(SOC)/gen/autoconf_vendor.h -I$(KDIR) -Wno-missing-prototypes -Wno-missing-declarations"
else ifeq ($(SAPPHIRE_MOD),tapas-extra)
ARGS = SOC=$(SOC) KBUILD_EXTRA_SYMBOLS="$(SOC)/Module.symvers" \
	KCFLAGS="-include $(K73CONF) -Werror=incompatible-function-pointer-types"
else ifeq ($(SAPPHIRE_MOD),adsprpc)
ARGS = SOC=$(SOC) KBUILD_EXTRA_SYMBOLS="$(SOC)/Module.symvers" \
	KCFLAGS="-include $(K73CONF) -Werror=incompatible-function-pointer-types -include $(TPCONF)"
else ifeq ($(SAPPHIRE_MOD),touch)
TP_INCS = $(TP)/touch-drivers/include
TP_DEFS = -DCONFIG_ARCH_KHAJE=1 -DCONFIG_MSM_TOUCH=1
ARGS = $(TP_COMMON) TOUCH_ROOT=$(SELF) CONFIG_MSM_TOUCH=m
else ifeq ($(SAPPHIRE_MOD),securemsm)
TP_INCS = $(SMINC) $(SELF)/smcinvoke
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) SSG_MODULE_ROOT=$(SELF) CONFIG_DISABLE_TEST_MODULES=y
else ifeq ($(SAPPHIRE_MOD),rmnet_core)
TP_INCS = $(RMINC) $(SELF)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) RMNET_CORE_ROOT=$(SELF)
else ifeq ($(SAPPHIRE_MOD),rmnet_wlan)
TP_INCS = $(RMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) RMNET_CORE_INC_DIR=$(TP)/datarmnet/core
else ifeq ($(SAPPHIRE_MOD),mmrm)
TP_INCS = $(MMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) MMRM_ROOT=$(SELF) CONFIG_MSM_MMRM=m
else ifeq ($(SAPPHIRE_MOD),display)
TP_INCS = $(SMINC) $(TP)/mm-drivers/msm_ext_display/include
TP_DEFS = -DCONFIG_ARCH_KHAJE=1 -DCONFIG_DRM_MSM=1 -include drm/drm_print.h
ARGS = $(TP_COMMON) DISPLAY_ROOT=$(SELF) CONFIG_DRM_MSM=m CONFIG_DRM_OPLUS=n CONFIG_DRM_OPLUS_NOTIFY=n
else ifeq ($(SAPPHIRE_MOD),graphics)
TP_INCS = $(MMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1 -DCONFIG_QCOM_KGSL=1 -DCONFIG_ARM_SMMU=1
ARGS = $(TP_COMMON) KGSL_PATH=$(SELF) CONFIG_QCOM_KGSL=m CONFIG_ARM_SMMU=m
else ifeq ($(SAPPHIRE_MOD),camera)
TP_INCS = $(SMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1 -DCONFIG_ARCH_BENGAL=1
ARGS = $(TP_COMMON) CAMERA_KERNEL_ROOT=$(SELF) MODNAME=camera CONFIG_ARCH_BENGAL=y
else ifeq ($(SAPPHIRE_MOD),video)
TP_INCS = $(SMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) VIDEO_ROOT=$(SELF)
else ifeq ($(SAPPHIRE_MOD),audio)
TP_INCS = $(MMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) AUDIO_ROOT=$(SELF) MODNAME=audio_dlkm
else ifeq ($(SAPPHIRE_MOD),wlan_platform)
TP_INCS = $(RMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) WLAN_PLATFORM_ROOT=$(SELF) CONFIG_CNSS_UTILS=m CONFIG_CNSS_GENL=m \
	CONFIG_WCNSS_MEM_PRE_ALLOC=m CONFIG_CNSS_QMI_SVC=m CONFIG_CNSS_OUT_OF_TREE=y \
	CONFIG_ICNSS2=m CONFIG_ICNSS2_QMI=y
else ifeq ($(SAPPHIRE_MOD),bt)
TP_INCS = $(MMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) BT_ROOT=$(SELF) CONFIG_MSM_BT_POWER=m CONFIG_BTFM_SLIM=m CONFIG_I2C_RTC6226_QCA=m
else ifeq ($(SAPPHIRE_MOD),wlan)
TP_INCS = $(RMINC)
TP_DEFS = -DCONFIG_ARCH_KHAJE=1
ARGS = $(TP_COMMON) WLAN_ROOT=$(SELF) WLAN_COMMON_ROOT=../qca-wifi-host-cmn MODNAME=wlan \
	DEVNAME=wlan WLAN_CTRL_NAME=wlan WLAN_PROFILE=wlan CONFIG_CNSS_OUT_OF_TREE=y \
	CONFIG_ICNSS2=m CONFIG_QCA_CLD_WLAN=m
else ifeq ($(SAPPHIRE_MOD),sapphire-extra)
ARGS = SOC=$(SOC) SX=$(SELF) KBUILD_EXTRA_SYMBOLS="$(SOC)/Module.symvers" \
	KCFLAGS="-include $(K73CONF) -Werror=incompatible-function-pointer-types"
else ifeq ($(SAPPHIRE_MOD),sapphire-auth)
ARGS = SOC=$(SOC) SX=$(SELF) \
	KBUILD_EXTRA_SYMBOLS="$(SOC)/Module.symvers $(XM)/sapphire-extra/Module.symvers" \
	KCFLAGS="-include $(K73CONF) -Werror=incompatible-function-pointer-types -I$(XM)/sapphire-extra/include -I$(SOC)/include -I$(SOC)/include/uapi -Wno-missing-prototypes -Wno-missing-declarations -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Wno-error -Wno-format -Wno-strict-prototypes -Wno-format-insufficient-args"
else ifeq ($(SAPPHIRE_MOD),sapphire-camera)
ARGS = KERNEL_SRC=$(KDIR) KERNEL_ROOT=$(KDIR) CONFIG_ARCH_KHAJE=y \
	KBUILD_EXTRA_SYMBOLS="$(call tp_except,camera)" \
	NOSTDINC_FLAGS="-nostdinc -I$(SOC)/include -I$(SOC)/include/uapi $(call incs,$(SMINC))" \
	KCFLAGS="-include $(K73CONF) -Wno-error -include $(TPCONF) $(TP_UFLAGS) -DCONFIG_ARCH_KHAJE=1 -DCONFIG_ARCH_BENGAL=1" \
	CAMERA_KERNEL_ROOT=$(SELF) MODNAME=camera CONFIG_ARCH_BENGAL=y
else ifeq ($(SAPPHIRE_MOD),sapphire-audio)
ARGS = KERNEL_SRC=$(KDIR) KERNEL_ROOT=$(KDIR) CONFIG_ARCH_KHAJE=y \
	KBUILD_EXTRA_SYMBOLS="$(call tp_except,audio)" \
	NOSTDINC_FLAGS="-nostdinc -I$(SOC)/include -I$(SOC)/include/uapi $(call incs,$(MMINC))" \
	KCFLAGS="-include $(K73CONF) -Wno-error -include $(TPCONF) $(TP_UFLAGS) -DCONFIG_ARCH_KHAJE=1" \
	AUDIO_ROOT=$(SELF) MODNAME=audio_dlkm
else ifeq ($(SAPPHIRE_MOD),sapphire-ipa)
ARGS = IPA_ROOT=$(SELF) KERNEL_SRC=$(KDIR) KERNEL_ROOT=$(KDIR) CONFIG_ARCH_KHAJE=y \
	KBUILD_EXTRA_SYMBOLS="$(call tp_except,audio)" \
	NOSTDINC_FLAGS="-nostdinc -I$(SELF)/include -I$(SELF)/include/uapi -I$(SOC)/include -I$(SOC)/include/uapi $(call incs,$(MMINC))" \
	KCFLAGS="-include $(K73CONF) -Wno-error -include $(TPCONF) $(TP_UFLAGS) -DCONFIG_ARCH_KHAJE=1"
else
$(error unknown SAPPHIRE_MOD '$(SAPPHIRE_MOD)')
endif

.PHONY: all modules modules_install clean
all: modules

modules clean:
	$(KMAKE) $(ARGS) $@

# Every entry installs under extra/<name>, so build/finalize can tell the
# copies of a module apart.
modules_install:
	$(KMAKE) $(ARGS) INSTALL_MOD_DIR=extra/$(SAPPHIRE_MOD) $@
