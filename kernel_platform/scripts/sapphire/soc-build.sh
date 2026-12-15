#!/bin/bash
K=~/lunaris/kernel/xiaomi/sapphire-6.18; P=$K/prebuilts; SOC=$K/soc; COMMON=$K/common
export PATH=$P/clang-repo/clang-r584948c/bin:$P/kbt/linux_musl-x86/bin:$P/make43/bin:$PATH
make -C $COMMON O=$K/out-gki ARCH=arm64 LLVM=1 LLVM_IAS=1 -j96 M="$SOC" \
  KBUILD_BUILD_USER=root KBUILD_BUILD_HOST=sanketrohilla \
  NOSTDINC_FLAGS="-nostdinc -I$SOC/include -I$SOC/include/uapi -I$SOC/arch/arm64/include" \
  KCFLAGS="-Wno-error -Werror=incompatible-function-pointer-types -include $SOC/gen/autoconf_vendor.h -I$COMMON -Wno-missing-prototypes -Wno-missing-declarations" \
  modules > ~/soc-build.log 2>&1
echo soc rc=$?
grep -E "error:|ERROR:" ~/soc-build.log | sort -u | head -20
