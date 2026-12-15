#!/bin/bash
K=~/lunaris/kernel/xiaomi/sapphire-6.18; P=$K/prebuilts
export PATH=$P/clang-repo/clang-r584948c/bin:$P/kbt/linux_musl-x86/bin:$P/make43/bin:$PATH
X=$K/vendor/sapphire-extra
make -C $K/common O=$K/out-gki ARCH=arm64 LLVM=1 LLVM_IAS=1 -j96 M=$X SOC=$K/soc SX=$X \
  KBUILD_EXTRA_SYMBOLS="$K/soc/Module.symvers" \
  KCFLAGS="-Werror=incompatible-function-pointer-types" -k modules "$@" > ~/sx-build.log 2>&1
echo rc=$?
grep -E "error:|ERROR:|undefined!" ~/sx-build.log | sort | uniq | head -${N:-60}
ls $X/*.ko 2>/dev/null | xargs -n1 basename
