#!/bin/bash
# FirstKernel 7.3 for sapphire/sapphiren: kernel + vendor modules + AnyKernel3 zip.
#
#   VARIANT       sukisu (default) | noksu
#   STAGE         all (default) | kernel | modules   (split for GitHub runners)
#   SUKISU_REF    SukiSU-Ultra branch/tag/commit (default: main)
#   LOCALVERSION  appended to the kernel release (default: -FirstKernel)
#   JOBS          parallel jobs (default: nproc)
#   clang, ld.lld, pahole, mkfs.erofs, depmod and lz4 must be in PATH (AOSP
#   Clang and kernel-build-tools; distro pahole 1.25 fails the BTF step).
#
# Layout: kernel/ = kernel tree, modules/ = vendor modules (LineageOS layout),
# ci/ = this script and the sapphire packaging bits. Output in out-release/.
set -euo pipefail
unset OMP_NUM_THREADS MKL_NUM_THREADS OPENBLAS_NUM_THREADS NUMEXPR_NUM_THREADS
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CI=$ROOT/ci; SAPP=$CI/sapphire
KSRC=$ROOT/kernel; MSRC=$ROOT/modules; OUT=$ROOT/out
VARIANT=${VARIANT:-sukisu}; STAGE=${STAGE:-all}; J=${JOBS:-$(nproc)}
LV=${LOCALVERSION--FirstKernel}
K=(make -C "$KSRC" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 -j"$J"
   LOCALVERSION="$LV" KBUILD_BUILD_USER=FirstKernel KBUILD_BUILD_HOST=sapphire)
step(){ echo "=== $* ($(date -u +%T)) ==="; }

# Vendor module entries, in build order (same list as the device BoardConfig)
ENTRIES=$(grep -v '^#' "$SAPP/modules.entries")

if [ "$STAGE" = all ] || [ "$STAGE" = kernel ]; then
  step "kernel ($VARIANT)"
  if [ "$VARIANT" = sukisu ]; then
    SK=$ROOT/SukiSU-Ultra
    if [ ! -d "$SK/kernel" ]; then
      git clone -q https://github.com/SukiSU-Ultra/SukiSU-Ultra.git "$SK"
      git -C "$SK" checkout -q "${SUKISU_REF:-main}"
    fi
    echo "SukiSU-Ultra $(git -C "$SK" describe --tags --always) ($(git -C "$SK" log -1 --format=%h))"
    ln -sfn ../../SukiSU-Ultra/kernel "$KSRC/drivers/kernelsu"
    # patch(1): git apply in a subdirectory silently skips the paths
    grep -q kernelsu "$KSRC/drivers/Makefile" ||
      patch -p1 --forward -d "$KSRC" < "$CI/patches/kernel-hook-up-KernelSU.patch"
  fi
  "${K[@]}" vendor/sapphire_defconfig
  if [ "$VARIANT" = sukisu ]; then
    "$KSRC/scripts/config" --file "$OUT/.config" --enable KSU --disable KSU_DEBUG --disable KPM
    "${K[@]}" olddefconfig
    grep -q '^CONFIG_KSU=y' "$OUT/.config" || { echo "CONFIG_KSU did not stick" >&2; exit 1; }
    # SukiSU only builds its preinit runner when the UAPI headers exist
    "${K[@]}" headers
  fi
  "${K[@]}" Image modules
  echo "kernel.release: $(cat "$OUT/include/config/kernel.release")"
fi
[ "$STAGE" = kernel ] && exit 0

step "vendor modules"
for e in $ENTRIES; do
  [ "$e" = build/finalize ] && continue
  echo "--- $e"
  make -C "$MSRC/$e" KERNEL_SRC="$KSRC" O="$OUT" LOCALVERSION="$LV" -j"$J"
done

step "install modules"
KREL=$(cat "$OUT/include/config/kernel.release")
W=$ROOT/out-pack; ST=$W/stage; rm -rf "$W"; mkdir -p "$W"
# sign-file from the kernel tree, against the host OpenSSL (sha512 signatures)
gcc -O2 -I "$KSRC/scripts" -I "$KSRC/include/uapi" -I "$KSRC/tools/include" \
  -o "$OUT/scripts/sign-file" "$KSRC/scripts/sign-file.c" -lcrypto
"${K[@]}" -s INSTALL_MOD_PATH="$ST" INSTALL_MOD_STRIP=1 DEPMOD=true modules_install
for e in $ENTRIES; do
  make -s -C "$MSRC/$e" KERNEL_SRC="$KSRC" O="$OUT" LOCALVERSION="$LV" \
    INSTALL_MOD_PATH="$ST" INSTALL_MOD_STRIP=1 DEPMOD=true modules_install
done
KM=$ST/lib/modules/$KREL
w=$(find "$KM" -name wlan.ko); [ -n "$w" ] && mv "$w" "$KM/qca_cld3_wlan.ko"
find "$KM" -name '*.ko' > "$W/all.txt"
dup=$(xargs -n1 basename < "$W/all.txt" | sort | uniq -d)
[ -z "$dup" ] || { echo "duplicate modules: $dup"; exit 1; }
echo "modules: $(wc -l < "$W/all.txt")"

# moddir LISTDIR DEST MOUNT [all]: copy the modules of LISTDIR's load lists
# (plus their dependencies; every module with "all") to DEST with modules.dep/alias/softdep like Lineage does
moddir(){
  local lists=$1 dest=$2 mp=$3 all=${4:-} d=$W/depmod.$(basename "$1")
  mkdir -p "$dest"; rm -rf "$d"; mkdir -p "$d/lib/modules/0.0/${mp}lib/modules"
  cp $(cat "$W/all.txt") "$d/lib/modules/0.0/${mp}lib/modules/"
  depmod -a -F "$OUT/System.map" -b "$d" 0.0
  local want=$W/want.$(basename "$1")
  if [ -n "$all" ]; then xargs -n1 basename < "$W/all.txt" | sed 's/\.ko$//' | sort -u > "$want"
  else cat "$lists"/modules.load* | sed 's/\.ko$//' | sort -u > "$want"; fi
  # dependencies of the listed modules
  python3 - "$d/lib/modules/0.0/modules.dep" "$want" <<'EOF'
import sys, os
dep = {}
for l in open(sys.argv[1]):
    a, _, b = l.partition(':')
    dep[os.path.basename(a).removesuffix('.ko')] = [os.path.basename(x).removesuffix('.ko') for x in b.split()]
want = [l.strip() for l in open(sys.argv[2]) if l.strip()]
seen = set()
def walk(m):
    if m in seen: return
    seen.add(m)
    for x in dep.get(m, []): walk(x)
for m in want:
    if m not in dep: sys.exit(f"listed module not built: {m}")
    walk(m)
open(sys.argv[2], 'w').write(''.join(m + '\n' for m in sorted(seen)))
EOF
  while read m; do cp "$d/lib/modules/0.0/${mp}lib/modules/$m.ko" "$dest/"; done < "$want"
  rm -rf "$d"; mkdir -p "$d/lib/modules/0.0/${mp}lib/modules"
  cp "$dest"/*.ko "$d/lib/modules/0.0/${mp}lib/modules/"
  depmod -ae -F "$OUT/System.map" -b "$d" 0.0
  sed -e 's/\(.*modules.*\):/\/\1:/g' -e 's/ \([^ ]*modules[^ ]*\)/ \/\1/g' \
    "$d/lib/modules/0.0/modules.dep" > "$dest/modules.dep"
  cp "$d/lib/modules/0.0/modules.softdep" "$d/lib/modules/0.0/modules.alias" "$dest/"
  for l in "$lists"/modules.load* "$lists"/modules.blocklist; do
    [ -f "$l" ] && cp "$l" "$dest/"
  done
  echo "$(basename "$1"): $(ls "$dest" | grep -c '\.ko$') modules"
}

step "vendor_boot modules (stage 1)"
moddir "$SAPP/vendor_ramdisk" "$W/stage1" ""
tar -C "$W/stage1" -czf "$W/stage1_modules.tar.gz" .

step "vendor_dlkm"
VD=$W/vendor_dlkm; mkdir -p "$VD"; cp -a "$SAPP/vendor_dlkm_etc" "$VD/etc"
# like Lineage: vendor_dlkm carries every module, vendor_boot a subset
moddir "$SAPP/vendor_dlkm" "$VD/lib/modules" "vendor_dlkm/" all
mkfs.erofs -z lz4hc,9 -C 4096 --mount-point /vendor_dlkm \
  --file-contexts "$SAPP/vendor_dlkm_file_contexts" -T 1230768000 \
  "$W/vendor_dlkm.img" "$VD"
command -v fsck.erofs >/dev/null && fsck.erofs "$W/vendor_dlkm.img"

step "AnyKernel3 zip"
case "$VARIANT" in sukisu) VL="SukiSU-Ultra" ;; *) VL="NoKSU" ;; esac
AK=$W/ak3; cp -a "$CI/ak3_template" "$AK"
cp -f "$SAPP/anykernel.sh" "$AK/anykernel.sh"
sed -i "s|^kernel\.string=.*|kernel.string=${KREL} (${VL}) for sapphire|" "$AK/anykernel.sh"
cp -f "$OUT/arch/arm64/boot/Image" "$W/stage1_modules.tar.gz" "$W/vendor_dlkm.img" "$AK/"
printf '%s\n' "========================================" "  ${KREL}" \
  "  ${VL} - Redmi Note 13 4G (sapphire/sapphiren)" "========================================" > "$AK/banner"
OUTD=$ROOT/out-release; mkdir -p "$OUTD"
ZIP="FirstKernel-${KREL%%-*}-${VL}-sapphire-$(date -u +%Y%m%d).zip"
rm -f "$OUTD/$ZIP"; (cd "$AK" && zip -qr9 "$OUTD/$ZIP" . -x '*.git*')
(cd "$OUTD" && sha256sum "$ZIP" | tee -a SHA256SUMS)
echo "=== DONE: $OUTD/$ZIP ==="
