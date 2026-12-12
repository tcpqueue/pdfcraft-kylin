#!/bin/bash
set -euo pipefail
arch=$1
dir=${PDFCRAFT_KYLIN_WORK:-/var/tmp/pdfcraft-kylin-0232}/apt-$arch
mkdir -p "$dir"/{lists,archives,empty}
touch "$dir/status"
if [ "$arch" = amd64 ]; then
  mirror=https://archive.ubuntu.com/ubuntu
else
  mirror=https://ports.ubuntu.com/ubuntu-ports
fi
key=${UBUNTU_ARCHIVE_KEYRING:-/usr/share/keyrings/ubuntu-archive-keyring.gpg}
for suite in jammy jammy-updates jammy-security; do
  echo "deb [arch=$arch signed-by=$key] $mirror $suite main universe"
done > "$dir/sources.list"
opts=(
  -o "APT::Architecture=$arch" -o "APT::Architectures=$arch"
  -o "Dir::Etc::sourcelist=$dir/sources.list" -o "Dir::Etc::sourceparts=$dir/empty"
  -o "Dir::Etc::parts=$dir/empty" -o "Dir::Etc::main=$dir/empty/apt.conf"
  -o "Dir::State::status=$dir/status" -o "Dir::State::lists=$dir/lists"
  -o "Dir::Cache::archives=$dir/archives" -o 'Dir::Cache::pkgcache=' -o 'Dir::Cache::srcpkgcache='
  -o Acquire::Languages=none -o Acquire::Retries=2 -o Debug::NoLocking=true
)
if [[ ${2:-} == busybox ]]; then
  cd "$dir"
  apt-get "${opts[@]}" download busybox-static
  for deb in busybox-static_*.deb; do dpkg-deb -x "$deb" busybox; done
  exit 0
fi
apt-get "${opts[@]}" update
apt-get "${opts[@]}" -y --download-only --no-install-recommends install \
  libc6 libgcc-s1 libstdc++6 libvulkan1 mesa-vulkan-drivers \
  libegl1 libegl-mesa0 libgl1 libgl1-mesa-dri libglx-mesa0 libgles2 \
  libwayland-client0 libwayland-cursor0 libwayland-egl1 \
  libx11-6 libx11-xcb1 libxcb1 libxcursor1 libxi6 libxrandr2 libxkbcommon0 libxkbcommon-x11-0 \
  libdbus-1-3 libfontconfig1 tesseract-ocr tesseract-ocr-chi-sim tesseract-ocr-chi-tra tesseract-ocr-eng tesseract-ocr-osd
