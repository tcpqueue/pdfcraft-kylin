#!/bin/bash
set -euo pipefail
arch=$1
root=${PDFCRAFT_KYLIN_WORK:?set PDFCRAFT_KYLIN_WORK to an absolute build directory}
case "$arch" in
  amd64) machine=x86_64 ; digest=8d92fda7d2f6d0c61cb753f025454197a5f4b6d0fe90fa6ce887fd2a0a7a5459 ;;
  arm64) machine=aarch64 ; digest=65cd30ba0e635cbeffb3a212e2012aa53e76d6a35bc71bbddd7dfc134a45d1e6 ;;
  *) exit 2 ;;
esac
mkdir -p -- "$root"
cd -- "$root"
image="pdfcraft-0.23.2-linux-$machine.AppImage"
if [[ ! -e $image ]]; then
  curl --fail --location --retry 3 --output "$image.part" \
    "https://github.com/storytold/pdfcraft/releases/download/v0.23.2/$image"
  printf '%s  %s\n' "$digest" "$image.part" | sha256sum -c -
  mv -- "$image.part" "$image"
fi
printf '%s  %s\n' "$digest" "$image" | sha256sum -c -
if [[ ! -d app-$machine ]]; then
  offset=$(python3 - "$image" <<'PY'
import mmap
import sys

with open(sys.argv[1], "rb") as source, mmap.mmap(source.fileno(), 0, access=mmap.ACCESS_READ) as elf:
    offset = elf.find(b"hsqs")
    if offset < 0:
        raise SystemExit("AppImage does not contain a SquashFS superblock")
    print(offset)
PY
  )
  unsquashfs -o "$offset" -d "app-$machine" "$image"
fi
