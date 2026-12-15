#!/bin/bash
cd ~/lunaris/kernel/xiaomi/sapphire-6.18
P=$PWD/prebuilts
export WS_ROOT=$PWD CI_ROOT=$PWD/ci VARIANT=${VARIANT:-noksu} LTO_MODE=${LTO_MODE:-thin} STAGE=${STAGE:-all} \
  BUILD_JOBS=${BUILD_JOBS:-64} LLD_THREADS=8 \
  CLANG_BIN=$P/clang-repo/clang-r584948c/bin KBUILD_TOOLS_BIN=$P/kbt/linux_musl-x86/bin MAKE43_BIN=$P/make43/bin
start=$(date +%s)
bash ci/scripts/build_all_ci.sh; rc=$?
echo "K618_BUILD rc=$rc time=$(( ($(date +%s)-start)/60 )) min"
