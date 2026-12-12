#!/bin/bash
set -euo pipefail
arch=$1
case "$arch" in
  amd64) machine=x86_64 ; triplet=x86_64-linux-gnu ; loader=ld-linux-x86-64.so.2 ;;
  arm64) machine=aarch64 ; triplet=aarch64-linux-gnu ; loader=ld-linux-aarch64.so.1 ;;
  *) exit 2 ;;
esac
root=${PDFCRAFT_KYLIN_WORK:-/var/tmp/pdfcraft-kylin-0232}
shared=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
origin="$root/app-$machine"
stage=$(mktemp -d -- "$root/build-$arch.XXXXXXXX")
version=${PDFCRAFT_KYLIN_VERSION:-0.23.2-kylin2}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+-kylin[1-9][0-9]*$ ]]
label="PdfCraft-$version-$arch"
binary_dir=${2:?pass the directory containing the rebuilt pdfcraft and pdfcraft-cli ELF files}
[[ -x $binary_dir/pdfcraft && -x $binary_dir/pdfcraft-cli ]]
bundle="$stage/$label"
app="$bundle/app"
runtime="$app/runtime"
tree="$stage/ubuntu"
licenses="$app/licenses/ubuntu"
mkdir -p "$runtime"/{lib,share/glvnd,share/vulkan} "$tree" "$licenses"
cp -a "$origin/usr" "$app/"
install -m755 "$binary_dir/pdfcraft" "$binary_dir/pdfcraft-cli" "$app/usr/bin/"
mkdir -p "$app/usr/share/icons/hicolor/256x256/apps"
cp "$origin/ai.storyteller.pdfcraft.png" "$app/usr/share/icons/hicolor/256x256/apps/ai.storyteller.pdfcraft.png"
printf '%s\n' "$machine" > "$app/architecture"
printf '%s\n' "$version" > "$app/package-version"
install -m755 "$shared/launch.sh" "$app/pdfcraft"
ln -s pdfcraft "$app/pdfcraft-cli"
install -m755 "$shared/install-offline.sh" "$bundle/install.sh"

inventory="$licenses/packages.tsv"
printf 'Package\tVersion\tArchitecture\tSource\tDeb SHA256\n' > "$inventory"
for deb in "$root/apt-$arch/archives/"*.deb; do
  name=$(dpkg-deb -f "$deb" Package)
  case "$name" in
    libpython*|libmpdec3|libsqlite3-0|libreadline8) continue ;;
    lib*|zlib1g|xkb-data|gcc-12-base|mesa-vulkan-drivers|tesseract-ocr*) ;;
    *) continue ;;
  esac
  dpkg-deb -x "$deb" "$tree"
  version=$(dpkg-deb -f "$deb" Version)
  architecture=$(dpkg-deb -f "$deb" Architecture)
  source=$(dpkg-deb -f "$deb" Source)
  hash=$(sha256sum "$deb")
  printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$version" "$architecture" "${source:-$name}" "${hash%% *}" >> "$inventory"
done

shopt -s nullglob
for dir in "$tree/lib/$triplet" "$tree/usr/lib/$triplet"; do
  for item in "$dir/"*.so*; do
    case "${item##*/}" in
      libvulkan_*) [[ ${item##*/} == libvulkan_lvp.so ]] || continue ;;
    esac
    cp -a "$item" "$runtime/lib/"
  done
done
install -m755 "$runtime/lib/$loader" "$app/usr/bin/kylin-loader"
for dir in "$tree/lib/$triplet" "$tree/usr/lib/$triplet"; do
  if [[ -d $dir/gconv ]]; then
    cp -a "$dir/gconv" "$runtime/lib/"
  fi
done
mkdir -p "$runtime/lib/dri"
cp -L "$tree/usr/lib/$triplet/dri/swrast_dri.so" "$runtime/lib/dri/"
cp "$tree/usr/share/glvnd/egl_vendor.d/50_mesa.json" "$runtime/share/glvnd/"
cp "$tree/usr/share/vulkan/icd.d/lvp_icd.$machine.json" "$runtime/share/vulkan/lvp.json"
cp -a "$tree/usr/share/X11" "$runtime/share/"
mkdir -p "$runtime/bin"
install -m755 "$tree/usr/bin/tesseract" "$runtime/bin/"
cp -a "$tree/usr/share/tesseract-ocr/4.00/tessdata" "$runtime/share/tessdata"
install -m755 "$shared/tesseract-kylin.sh" "$app/tesseract-kylin"

while IFS=$'\t' read -r name _; do
  [[ $name == Package ]] && continue
  copyright="$tree/usr/share/doc/$name/copyright"
  [[ ! -f $copyright ]] || cp -L "$copyright" "$licenses/$name.txt"
done < "$inventory"
cp -a /usr/share/common-licenses "$licenses/"

if [[ -f $shared/README-kylin.txt ]]; then
  install -m644 "$shared/README-kylin.txt" "$bundle/README.txt"
fi
ln -sfn "$bundle" "$root/bundle-offline-$arch"
printf '%s\n' "$bundle"
