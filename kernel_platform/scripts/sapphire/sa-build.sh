#!/bin/bash
K=~/lunaris/kernel/xiaomi/sapphire-6.18; P=$K/prebuilts
export PATH=$P/clang-repo/clang-r584948c/bin:$P/kbt/linux_musl-x86/bin:$P/make43/bin:$PATH
A=$K/vendor/sapphire-auth
make -C $K/common O=$K/out-gki ARCH=arm64 LLVM=1 LLVM_IAS=1 -j96 M=$A SOC=$K/soc SX=$A \
  KBUILD_EXTRA_SYMBOLS="$K/soc/Module.symvers $K/vendor/sapphire-extra/Module.symvers" \
  KCFLAGS="-Werror=incompatible-function-pointer-types -I$K/vendor/sapphire-extra/include -I$K/soc/include -I$K/soc/include/uapi -Wno-missing-prototypes -Wno-missing-declarations -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Wno-error -Wno-format -Wno-strict-prototypes -Wno-format-insufficient-args" \
  -k modules > ~/sa-build.log 2>&1
echo rc=$?
grep -E "error:|ERROR:|undefined!" ~/sa-build.log | sort -u | head -${N:-40}
ls $A/*.ko 2>/dev/null | xargs -rn1 basename
