#!/bin/bash
set -euo pipefail
export LC_ALL=C

if [[ $# != 3 ]]; then
    printf 'Usage: %s BUNDLE_DIR VERSION OUTPUT_DIR\n' "$0" >&2
    exit 2
fi
bundle=$(realpath -- "$1")
version=$2
output=$3
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+-kylin[1-9][0-9]*$ ]]; then
    printf 'Invalid package version: %s\n' "$version" >&2
    exit 2
fi

payload="$bundle/app"
case "$(cat "$payload/architecture")" in
    x86_64) arch=amd64; machine='Advanced Micro Devices X86-64' ;;
    aarch64) arch=arm64; machine='AArch64' ;;
    *) printf 'Unsupported payload architecture\n' >&2; exit 2 ;;
esac
for executable in pdfcraft pdfcraft-cli kylin-loader; do
    actual_machine=$(readelf -h "$payload/usr/bin/$executable" | sed -n 's/^ *Machine: *//p')
    if [[ $actual_machine != "$machine" ]]; then
        printf 'Unexpected architecture for %s: %s\n' "$executable" "$actual_machine" >&2
        exit 1
    fi
done
for file in pdfcraft pdfcraft-cli tesseract-kylin runtime/lib/libc.so.6 usr/share/pdfcraft/models/text-recognition.onnx; do
    if [[ ! -f $payload/$file ]]; then
        printf 'Missing bundle file: %s\n' "$file" >&2
        exit 1
    fi
done

mkdir -p -- "$output"
output=$(realpath -- "$output")
stage=$(mktemp -d)
archive=$(mktemp "$output/.pdfcraft-kylin.XXXXXXXX")
trap 'rm -rf -- "$stage"; rm -f -- "$archive"' EXIT
chmod 755 "$stage"
install -d "$stage"/{DEBIAN,opt,usr/bin,usr/share/applications,usr/share/doc/pdfcraft-kylin,usr/share/icons/hicolor/256x256/apps}
cp -a -- "$payload" "$stage/opt/pdfcraft-kylin"
printf '%s\n' "$version" > "$stage/opt/pdfcraft-kylin/package-version"
install -m644 "$payload/usr/share/icons/hicolor/256x256/apps/ai.storyteller.pdfcraft.png" \
    "$stage/usr/share/icons/hicolor/256x256/apps/pdfcraft-kylin.png"
install -m644 "$(dirname -- "$0")/INSTALL-DEB-zh-CN.txt" "$stage/usr/share/doc/pdfcraft-kylin/README.zh-CN"
install -m644 "$payload/usr/share/doc/pdfcraft/LICENSE-MIT" "$stage/usr/share/doc/pdfcraft-kylin/copyright"

# Keep the internal launcher names so both wrappers select the intended binary.
printf '#!/bin/sh\nexec /opt/pdfcraft-kylin/pdfcraft "$@"\n' > "$stage/usr/bin/pdfcraft-kylin"
printf '#!/bin/sh\nexec /opt/pdfcraft-kylin/pdfcraft-cli "$@"\n' > "$stage/usr/bin/pdfcraft-kylin-cli"
chmod 755 "$stage/usr/bin/pdfcraft-kylin" "$stage/usr/bin/pdfcraft-kylin-cli"
cat > "$stage/usr/share/applications/pdfcraft-kylin.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=PdfCraft
Name[zh_CN]=PdfCraft PDF 阅读与编辑
Name[zh_TW]=PdfCraft PDF 閱讀與編輯
Comment=Read and edit PDF files offline
Comment[zh_CN]=离线阅读与编辑 PDF 文件
Exec=/usr/bin/pdfcraft-kylin %F
Icon=pdfcraft-kylin
Terminal=false
Categories=Office;Viewer;
MimeType=application/pdf;
StartupNotify=true
StartupWMClass=ai.storyteller.pdfcraft
DESKTOP

size=$(du -sk -- "$stage" | cut -f1)
cat > "$stage/DEBIAN/control" <<CONTROL
Package: pdfcraft-kylin
Version: $version
Section: text
Priority: optional
Architecture: $arch
Maintainer: PdfCraft Kylin Maintainers <44940833+tcpqueue@users.noreply.github.com>
Installed-Size: $size
Depends: bash, coreutils
Homepage: https://github.com/tcpqueue/pdfcraft-kylin
Description: Offline PDF reader and editor for Kylin Desktop
 Includes a private runtime, graphics libraries and English and Chinese OCR
 models for installation and local PDF processing without network access.
CONTROL
(
    cd "$stage"
    find opt usr -type f -print0 | sort -z | xargs -0 md5sum > DEBIAN/md5sums
)

# Kylin V10 2020 ships dpkg 1.18. Both members use gzip for compatibility.
dpkg-deb --root-owner-group -Zgzip -z3 --build "$stage" "$archive" >&2
target="$output/pdfcraft-kylin_${version}_${arch}.deb"
chmod 644 "$archive"
mv -f -- "$archive" "$target"
printf '%s\n' "$target"
