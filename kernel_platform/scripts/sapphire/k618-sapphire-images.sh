#!/bin/bash
# Build sapphire test images from the 6.18 build outputs + the Lunaris vanilla images.
#   boot.img        vanilla boot.img header/cmdline, 6.18 Image
#   vendor_boot.img vanilla vendor_boot (our sapphire DTB kept), first-stage lib/modules
#                   replaced with 6.18 modules picked by the sapphire modules.load lists
#   vendor_dlkm.img vanilla etc/ + every 6.18 module (their assembler)
# dtbo and system_dlkm stay the vanilla ones.
set -euo pipefail
WS=$HOME/lunaris/kernel/xiaomi/sapphire-6.18
VAN=${VAN:-$HOME/k618-gms-orig}
DEV=$HOME/lunaris/device/xiaomi/sapphire/modules
HOSTBIN=$HOME/lunaris/out/host/linux-x86/bin
KBT=$WS/prebuilts/kbt/linux_musl-x86/bin
CLANG=$WS/prebuilts/clang-repo/clang-r584948c/bin
OUTI=${OUTI:-$HOME/k618-images}
W=$HOME/k618-work
export PATH=$CLANG:$KBT:$HOSTBIN:$PATH
KOUT=$WS/out-gki
KREL=$(cat $KOUT/include/config/kernel.release)
echo "kernel.release=$KREL"
rm -rf $W $OUTI; mkdir -p $W $OUTI

# ---- sapphire assets: their assets + our first-stage lists + vanilla vendor_dlkm etc/
A=$W/assets; cp -a $WS/ci/assets $A
for l in $A/stage1_modules.load $A/stage1_modules.load.recovery; do grep -vxE "${S1_STRIP:-onewire_gpio.ko|batt-ds28e16.ko}" $l > $l.t; mv $l.t $l; done
[ "${S1:-topaz}" = sapphire ] && cp $DEV/vendor_ramdisk/modules.load $A/stage1_modules.load
[ "${S1:-topaz}" = sapphire ] && cp $DEV/vendor_ramdisk/modules.load.recovery $A/stage1_modules.load.recovery
rm -rf $A/vendor_dlkm_etc; mkdir -p $W/vdlkm_van
fsck.erofs --extract=$W/vdlkm_van $VAN/vendor_dlkm.img >/dev/null
cp -a $W/vdlkm_van/etc $A/vendor_dlkm_etc
# blocklist: theirs + ours
if [ "${S1:-topaz}" = minimal ]; then
  grep -vxE "${S1_DROP:-ant_check.ko|ant_check_div.ko|simtray.ko|mi_memory.ko|perf_helper.ko|zram.ko|zsmalloc.ko|qcom_llcc_pmu.ko|qcom_scmi_client.ko|qcom-pmu-lib.ko|dcc_v2.ko|iommu-logger.ko|icc-debug.ko|qti-regmap-debugfs.ko|qcom_sdei.ko|debug_symbol.ko|minidump.ko|memory_dump_v2.ko|mem-offline.ko|clk-dummy.ko|stub-regulator.ko|qcom_soc_wdt.ko|qcom_wdt_core.ko|phy-qcom-ufs-qrbtc-sdm845.ko|qrng_dlkm.ko|qseecom_dlkm.ko}" $A/stage1_modules.load > $A/s1.tmp; mv $A/s1.tmp $A/stage1_modules.load
  cp $A/stage1_modules.load $A/stage1_modules.load.recovery
fi
grep -h "^blocklist" $DEV/vendor_dlkm/modules.blocklist >> $A/modules.blocklist || true
for m in ${VDLKM_BLOCK:-onewire_gpio batt-ds28e16}; do echo "blocklist $m" >> $A/modules.blocklist; done

# ---- stage 1 (vendor_boot lib/modules) and vendor_dlkm, with their assemblers
python3 $WS/ci/scripts/build_stage1_ci.py --kout $KOUT --soc $WS/soc --payload $WS/payload_mods \
  --tpmods $WS/tpmods --qcom-mods $WS/qcom-modules --vendor-dir $WS/vendor --assets $A \
  --strip $(command -v llvm-strip) --check-modules $WS/ci/scripts/check_modules.py \
  --out-tar $W/stage1.tar.gz
python3 $WS/ci/scripts/build_vendor_dlkm_ci.py --kout $KOUT --soc $WS/soc --payload $WS/payload_mods \
  --tpmods $WS/tpmods --qcom-mods $WS/qcom-modules --vendor-dir $WS/vendor --assets $A \
  --strip $(command -v llvm-strip) --check-modules $WS/ci/scripts/check_modules.py \
  --mkfs-erofs $(command -v mkfs.erofs) --fsck-erofs $(command -v fsck.erofs) \
  --out-img $OUTI/vendor_dlkm.img

# ---- which first-stage modules of the sapphire lists are missing
mkdir -p $W/s1; tar -xzf $W/stage1.tar.gz -C $W/s1
n(){ sed 's#.*/##' "$1" | sort -u; }
echo "== sapphire first-stage modules NOT built for 6.18:"
comm -23 <(n $DEV/vendor_ramdisk/modules.load.recovery | cat - <(n $DEV/vendor_ramdisk/modules.load) | sort -u) <(ls $W/s1 | grep '\.ko$' | sort -u) | tr '\n' ' '; echo
echo "== stage1: load=$(wc -l < $W/s1/modules.load) recovery=$(wc -l < $W/s1/modules.load.recovery) total_ko=$(ls $W/s1/*.ko | wc -l)"

# ---- boot.img
unpack_bootimg --boot_img $VAN/boot.img --out $W/boot --format mkbootimg > $W/boot.args
eval "ARGS=($(cat $W/boot.args))"
for i in "${!ARGS[@]}"; do [ "${ARGS[$i]}" = "--kernel" ] && ARGS[$((i+1))]=$KOUT/arch/arm64/boot/Image; done
DBG_CMDLINE="${DBG_CMDLINE:-console=tty0 ignore_loglevel initcall_debug panic=0 clk_ignore_unused pd_ignore_unused androidboot.init_fatal_panic=true printk.devkmsg=on}"
if [ "${DBG:-0}" = 1 ]; then
  found=0
  for i in "${!ARGS[@]}"; do [ "${ARGS[$i]}" = "--cmdline" ] && { ARGS[$((i+1))]="${ARGS[$((i+1))]} $DBG_CMDLINE"; found=1; }; done
  [ $found = 1 ] || ARGS+=(--cmdline "$DBG_CMDLINE")
  echo "boot cmdline: $DBG_CMDLINE"
fi
mkbootimg "${ARGS[@]}" --output $OUTI/boot.img

# ---- vendor_boot.img: swap lib/modules in every vendor ramdisk fragment that has it
unpack_bootimg --boot_img $VAN/vendor_boot.img --out $W/vb --format mkbootimg > $W/vb.args
eval "VARGS=($(cat $W/vb.args))"
swapped=0
for f in $W/vb/vendor_ramdisk*; do
  d=$W/rd_$(basename $f); mkdir -p $d
  lz4 -dc $f | (cd $d && cpio -idm --quiet)
  if [ -d $d/lib/modules ]; then
    rm -rf $d/lib/modules/*; tar -xzf $W/stage1.tar.gz -C $d/lib/modules
    if [ -n "${EXTRA_RDINIT:-}" ]; then cp $EXTRA_RDINIT $d/k618dbg; chmod 755 $d/k618dbg; echo "added /k618dbg"; [ -n "${EXTRA_LOADLIST:-}" ] && cp $EXTRA_LOADLIST $d/lib/modules/k618.load && echo "added k618.load"; fi
    chmod 755 $d/lib/modules; (cd $d && find . -mindepth 1 | sed "s#^\./##" | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet) | lz4 -l -12 --favor-decSpeed > $f.new
    mv $f.new $f; swapped=$((swapped+1)); echo "swapped lib/modules in $(basename $f)"
  fi
done
[ $swapped -gt 0 ] || { echo "no lib/modules in vendor ramdisks"; exit 1; }
if [ "${DBG:-0}" = 1 ] && [ "${DBG_NOFB:-0}" != 1 ]; then
  python3 $HOME/k618-dtb-fb.py "$W/vb/dtb"
fi
mkbootimg "${VARGS[@]}" --vendor_boot $OUTI/vendor_boot.img
# keep the vanilla partition sizes (no AVB: vbmeta verification is disabled)
ls -la $OUTI; (cd $OUTI && sha256sum *.img | tee SHA256SUMS)
echo IMAGES_DONE
