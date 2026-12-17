#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0
#
# Last step of the sapphire external module build (build/finalize).
#
# Several entries build modules with the same name (the sapphire ports of
# camera, audio and the charger drivers replace the SoC and techpack ones,
# and some SoC drivers replace GKI ones). modules.map names, for every module
# that ships, the entry it comes from ("kernel" for the kernel's own modules);
# every other installed .ko is removed, so LineageOS sees one copy of each.
import os
import sys

root, mapfile = sys.argv[1], sys.argv[2]
want = {}
with open(mapfile) as f:
    for line in f:
        line = line.split("#", 1)[0].split()
        if len(line) == 2:
            want[line[0]] = line[1]

mods = os.path.join(root, "lib", "modules")
releases = os.listdir(mods)
if len(releases) != 1:
    sys.exit(f"finalize: expected one kernel release in {mods}, found {releases}")
base = os.path.join(mods, releases[0])

kept, removed = {}, 0
for r, _, files in os.walk(base):
    for f in files:
        if not f.endswith(".ko"):
            continue
        path = os.path.join(r, f)
        rel = os.path.relpath(path, base).split(os.sep)
        src = rel[1] if rel[0] == "extra" else "kernel"
        if want.get(f) == src and f not in kept:
            kept[f] = path
        else:
            os.remove(path)
            removed += 1

missing = sorted(set(want) - set(kept))
if missing:
    sys.exit("finalize: modules not built: " + " ".join(missing))
print(f"finalize: {len(kept)} modules kept, {removed} other copies removed")
