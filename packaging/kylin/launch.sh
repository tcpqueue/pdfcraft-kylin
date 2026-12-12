#!/bin/bash
set -euo pipefail

app_dir=$(cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd -P)
case "$(basename -- "$0")" in
  pdfcraft-cli) program=pdfcraft-cli ;;
  *) program=pdfcraft ;;
esac

expected_arch=$(cat "$app_dir/architecture")
if [[ $(uname -m) != "$expected_arch" ]]; then
  printf '此安装包需要 %s，当前机器为 %s。\n' "$expected_arch" "$(uname -m)" >&2
  exit 1
fi

runtime="$app_dir/runtime"
unset LD_LIBRARY_PATH LD_PRELOAD LD_AUDIT
export GCONV_PATH="$runtime/lib/gconv"
export PDFCRAFT_MODELS="$app_dir/usr/share/pdfcraft/models"
export PDFCRAFT_CLI_EXECUTABLE="$app_dir/pdfcraft-cli"
export CUPS_SERVER=/run/cups/cups.sock
if [[ -x $app_dir/tesseract-kylin ]]; then
  export PDFCRAFT_TESSERACT="$app_dir/tesseract-kylin"
fi
if [[ $program == pdfcraft ]]; then
  export VK_DRIVER_FILES="$runtime/share/vulkan/lvp.json"
  export VK_ICD_FILENAMES="$VK_DRIVER_FILES"
  export VK_LOADER_LAYERS_DISABLE='~implicit~'
  export __EGL_VENDOR_LIBRARY_FILENAMES="$runtime/share/glvnd/50_mesa.json"
  export LIBGL_DRIVERS_PATH="$runtime/lib/dri"
  export LIBGL_ALWAYS_SOFTWARE=1
  export GALLIUM_DRIVER=llvmpipe
  export XKB_CONFIG_ROOT="$runtime/share/X11/xkb"
  export LIBXCB_ALLOW_SLOPPY_LOCK=1
  if [[ -n ${DISPLAY:-} ]]; then
    unset WAYLAND_DISPLAY WAYLAND_SOCKET
  fi
fi

exec "$app_dir/usr/bin/kylin-loader" --inhibit-cache --library-path "$runtime/lib" \
  --argv0 "$app_dir/usr/bin/$program" "$app_dir/usr/bin/$program" "$@"
