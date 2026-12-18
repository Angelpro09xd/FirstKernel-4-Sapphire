# FirstKernel 7.3 for sapphire

Linux 7.3 (Android Common Kernel `android18-7.3`) for the Redmi Note 13 4G,
`sapphire` and `sapphiren` (SM6225 / khaje). Qualcomm never released khaje
for this kernel, so the platform and Xiaomi drivers are ported by hand.

| Path       | Contents |
|------------|----------|
| `kernel/`  | the kernel tree: ACK android18-7.3 with its full history, plus the sapphire commits (`vendor/sapphire_defconfig`) |
| `modules/` | the vendor modules (Qualcomm techpacks + sapphire drivers) in the LineageOS layout, with their full history |
| `ci/`      | `build.sh` (kernel, modules, AnyKernel3 zip) and the sapphire packaging bits |

`kernel/` and `modules/` are the `lineage-23.2-7.3` branches of
[kernel_xiaomi_sapphire](https://github.com/The-Angel-Place-Sapphire/kernel_xiaomi_sapphire) and
[kernel_xiaomi_sapphire-modules](https://github.com/The-Angel-Place-Sapphire/kernel_xiaomi_sapphire-modules),
which build the same kernel inline from an AOSP/LineageOS tree.

## Status

Tested on Lunaris AOSP 3.14 (Android 16), sapphiren: display, touch,
brightness, audio (both speakers, mic), Bluetooth, Wi-Fi, mobile data, SIM,
fingerprint, vibration, NFC, GPS, camera, charging and battery authentication.

Known: USB tethering does not start (the `gsi` USB function the vendor init
scripts ask for is not built).

## Porting notes (7.3 changes the vendor drivers had to follow)

- `GPIO_SHARED`: 7.x claims every GPIO the device tree lists in more than one
  node; the panel, touch and camera drivers then got `-EBUSY`. Made optional
  and disabled in the defconfig.
- shmem only has `.mmap_prepare`: ashmem maps its backing file through it.
- vb2 queues need a lock; DRM bridges must come from `devm_drm_bridge_alloc()`
  with atomic state hooks.
- The bootloader splash memory stays reserved: freeing it hangs the SoC.

## Building

GitHub Actions: run **Build FirstKernel 7.3 (sapphire)** on the
`FirstKernel-7.3-CI` branch (SukiSU-Ultra, no root, or both). It produces an
AnyKernel3 zip to flash from a custom recovery (OrangeFox).

Locally, with AOSP Clang (r584948c) and kernel-build-tools (`linux_musl-x86/bin`)
first in `PATH`; the pahole 1.25 of most distros fails the BTF step on this
config:

```
VARIANT=sukisu bash ci/build.sh     # or VARIANT=noksu
```

The zip flashes the kernel to `boot`, swaps the first stage modules inside
`vendor_boot` and writes `vendor_dlkm` of the active slot.
