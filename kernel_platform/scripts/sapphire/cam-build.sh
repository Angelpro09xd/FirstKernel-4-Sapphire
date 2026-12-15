#!/bin/bash
# Rebuild only the camera techpack, mirroring build_all_ci.sh phase 4.
set -e
K=~/lunaris/kernel/xiaomi/sapphire-6.18; cd $K
COMMON=$K/common OUT=$K/out-gki SOC=$K/soc TP=$K/qcom-modules/vendor/qcom/opensource
ASSETS=$K/ci/assets; LOGDIR=$K/logs
export PATH=$K/prebuilts/clang-repo/clang-r584948c/bin:$K/prebuilts/kbt/linux_musl-x86/bin:$K/prebuilts/make43/bin:$PATH
TP_UFLAGS=$(grep '^TP_UFLAGS=' $K/ci/scripts/build_all_ci.sh | cut -d'"' -f2)
SYMS="$SOC/Module.symvers"; for s in $LOGDIR/*.symvers; do [ "$(basename $s)" = camera.symvers ] || SYMS="$SYMS $s"; done
D=${CAMD:-$TP/camera-kernel}
EI="-I$TP/securemsm-kernel/include -I$TP/securemsm-kernel/include/linux"
make -C $COMMON O=$OUT ARCH=arm64 LLVM=1 LLVM_IAS=1 M=$D -j${N:-64} modules \
  KERNEL_SRC=$COMMON KERNEL_ROOT=$COMMON KBUILD_BUILD_USER=root KBUILD_BUILD_HOST=sanketrohilla \
  CONFIG_ARCH_KHAJE=y KBUILD_EXTRA_SYMBOLS="$SYMS" \
  NOSTDINC_FLAGS="-nostdinc -I$SOC/include -I$SOC/include/uapi $EI" \
  KCFLAGS="-Wno-error -include $ASSETS/tp-autoconf.h $TP_UFLAGS -DCONFIG_ARCH_KHAJE=1 -DCONFIG_ARCH_BENGAL=1" \
  CAMERA_KERNEL_ROOT=$D MODNAME=camera CONFIG_ARCH_BENGAL=y > ~/cam-build.log 2>&1 || { tail -30 ~/cam-build.log; exit 1; }
[ -n "$CAMD" ] || cp $D/Module.symvers $LOGDIR/camera.symvers
[ -n "$CAMD" ] && cp $D/camera.ko $K/payload_mods/camera.ko || find $D -name camera.ko -exec cp -f {} $K/tpmods/ \;
echo "built $(ls -la $K/tpmods/camera.ko)"
