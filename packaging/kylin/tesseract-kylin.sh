#!/bin/bash
set -euo pipefail
app_dir=$(cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd -P)
runtime="$app_dir/runtime"
export TESSDATA_PREFIX="$runtime/share/tessdata"
exec "$app_dir/usr/bin/kylin-loader" --inhibit-cache --library-path "$runtime/lib" "$runtime/bin/tesseract" "$@"
