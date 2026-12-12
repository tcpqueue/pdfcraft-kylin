#!/bin/bash
set -euo pipefail

bundle=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
base="${XDG_DATA_HOME:-$HOME/.local/share}"
if [[ $EUID == 0 ]]; then
  printf '请用日常桌面账号运行安装脚本。\n' >&2
  exit 1
fi
if [[ $base != /* || $base == *$'\n'* || $base == *$'\r'* || $base == *$'\t'* || $base == *:* ]]; then
  printf '安装目录须为绝对路径，且不能含冒号、制表或换行符。\n' >&2
  exit 1
fi
app_home="$base/pdfcraft-kylin"
entries="$base/applications"
entry="$entries/ai.storyteller.pdfcraft-kylin.desktop"
payload="$bundle/app"
version=$(cat "$payload/package-version")
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+-kylin[1-9][0-9]*$ ]]; then
  printf '安装包的版本信息有误。\n' >&2
  exit 1
fi
if [[ $# != 0 && ! ( $# == 1 && $1 == --uninstall ) ]]; then
  printf '用法：bash install.sh [--uninstall]\n' >&2
  exit 2
fi

mkdir -p -- "$base"
# Lock lives beside the installation so uninstall cannot remove an in-use lock inode.
exec 9> "$base/.pdfcraft-kylin.lock"
flock -x 9
if [[ $# == 1 ]]; then
  rm -f -- "$entry"
  rm -rf -- "$app_home"
  printf '已卸载 PdfCraft。\n'
  exit 0
fi

"$payload/pdfcraft" --version
active=$(readlink -- "$app_home/current" || true)
if [[ $active =~ ^[0-9]+\.[0-9]+\.[0-9]+-kylin[1-9][0-9]*$ ]] && dpkg --compare-versions "$version" lt "$active"; then
  printf '当前已安装 %s，退出以免用 %s 覆盖较新的版本。\n' "$active" "$version" >&2
  exit 1
fi
mkdir -p -- "$app_home" "$entries"
stage=$(mktemp -d -- "$app_home/.install.XXXXXXXX")
desktop_stage=''
trap 'rm -rf -- "$stage"; [[ -z $desktop_stage ]] || rm -f -- "$desktop_stage"' EXIT
destination="$app_home/$version"
if [[ ! -e $destination ]]; then
  cp -a -- "$payload" "$stage/app"
  "$stage/app/pdfcraft" --version >/dev/null
  mv -T -- "$stage/app" "$destination"
else
  "$destination/pdfcraft" --version >/dev/null
fi

launcher="$app_home/current/pdfcraft"
launcher=${launcher//\\/\\\\\\\\}
launcher=${launcher//\"/\\\\\"}
launcher=${launcher//\$/\\\\\$}
launcher=${launcher//\`/\\\\\`}
launcher=${launcher//%/%%}
icon="$app_home/current/usr/share/icons/hicolor/256x256/apps/ai.storyteller.pdfcraft.png"
icon=${icon//\\/\\\\}
desktop_stage=$(mktemp -- "$entries/.pdfcraft.XXXXXXXX")
cat > "$desktop_stage" <<EOF
[Desktop Entry]
Type=Application
Name=PdfCraft
Name[zh_CN]=PdfCraft PDF 阅读与编辑
Exec="$launcher" %F
Icon=$icon
Terminal=false
Categories=Office;Viewer;
MimeType=application/pdf;
StartupNotify=true
EOF
chmod 644 -- "$desktop_stage"
ln -s -- "$version" "$stage/current"
mv -fT -- "$stage/current" "$app_home/current"
mv -fT -- "$desktop_stage" "$entry"
desktop_stage=''
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$entries" >/dev/null 2>&1 || true
fi
printf '已安装 %s。请在应用菜单搜索 PdfCraft。\n终端入口：%s\n' "$version" "$app_home/current/pdfcraft"
