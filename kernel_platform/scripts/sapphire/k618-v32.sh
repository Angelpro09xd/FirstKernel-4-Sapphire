#!/bin/bash
# Full 6.18 rebuild as 6.18.67-FirstKernel-WIP, then sapphire modules + images v24.
K=~/lunaris/kernel/xiaomi/sapphire-6.18
sed -i 's/LOCALVERSION="${LOCALVERSION:--cronoxremix-v1.0}"/LOCALVERSION="${LOCALVERSION:--FirstKernel-WIP}"/' $K/ci/scripts/build_all_ci.sh
sed -i 's/^CONFIG_LOCALVERSION=.*/CONFIG_LOCALVERSION="-FirstKernel-WIP"/' $K/ci/assets/gki_618.config
: ${SKIPBUILD:=0}; [ $SKIPBUILD = 1 ] || { bash ~/k618-build.sh > ~/k618-build.log 2>&1; }
ls $K/out-gki/arch/arm64/boot/Image >/dev/null || exit 1
N=64 bash ~/sx-build.sh > ~/sx-build.log 2>&1 || { echo SX FAILED; exit 1; }
N=64 bash ~/sa-build.sh > ~/sa-build.log 2>&1 || { echo SA FAILED; exit 1; }
CAMD=$K/vendor/sapphire-camera N=96 bash ~/cam-build.sh > /dev/null 2>&1 || { echo CAM FAILED; exit 1; }
cp $K/vendor/sapphire-extra/*.ko $K/vendor/sapphire-auth/*.ko $K/payload_mods/
cp $K/vendor/sapphire-camera/camera.ko $K/payload_mods/camera.ko
find $K/vendor/sapphire-audio -name "*.ko" -exec cp {} $K/payload_mods/ \;
N=96 bash ~/ipa-build.sh > /dev/null 2>&1 || { echo IPA FAILED; exit 1; }
find $K/vendor/sapphire-ipa -name "*.ko" -exec cp {} $K/payload_mods/ \;
cp $K/soc/msm_geni_serial.ko $K/payload_mods/msm_geni_serial.ko
rm -f $K/payload_mods/msm_poweroff.ko
BL="goodix_fp fpc1020_platform_tee onewire_gpio batt-ds28e16 nopmi-chg sm5602_fg sc8551_charger ln8000_charger bq2589x_charger tcpc_rt1711h tcpc_class rt_pd_manager xm_pd_adapter xm_adapter_class focaltech_fts_i2c goodix_ts nt36xxx-i2c synaptics_tcm_ts xiaomi_touch"
VDLKM_BLOCK="$BL" DBG=1 DBG_NOFB=1 S1=topaz DBG_CMDLINE="printk.devkmsg=on androidboot.init_fatal_panic=true panic=0" OUTI=$HOME/k618-images-v32 ~/k618-sapphire-images.sh > ~/k618-images-v32.log 2>&1 || { echo IMAGES FAILED; tail ~/k618-images-v32.log; exit 1; }
strings $K/out-gki/arch/arm64/boot/Image | grep -m1 "Linux version"
P=$K/prebuilts/clang-repo/clang-r584948c/bin
$P/llvm-modinfo 2>/dev/null; modinfo -F vermagic $K/payload_mods/camera.ko 2>/dev/null || strings $K/payload_mods/camera.ko | grep -m1 vermagic
echo V24_DONE
