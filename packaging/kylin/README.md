# 银河麒麟离线包维护说明

当前发布基于 [上游 PdfCraft v0.23.2](https://github.com/storytold/pdfcraft/releases/tag/v0.23.2)，提交 `1955e5635f37405e001a086eb00f06762d3296a7`。联网功能处置见 [联网功能清单](NETWORK.md)。

## 在联网构建机上打包

用 Ubuntu 22.04 LTS 构建，以 glibc 2.35 为运行库基线。构建机需要 Rust 1.95.0、GCC、Git、curl、python3、pkg-config、squashfs-tools 和 Ubuntu 归档密钥环。交叉编译需要 `gcc-aarch64-linux-gnu`、`g++-aarch64-linux-gnu` 和 `libc6-dev-arm64-cross`。

```bash
export PDFCRAFT_KYLIN_WORK="$PWD/.kylin-build"
export PDFCRAFT_KYLIN_VERSION=0.23.2-kylin2
export PDFCRAFT_OFFLINE_EDITION=1
export PDFCRAFT_BUILD_LABEL=kylin.offline.1
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc
export CC_aarch64_unknown_linux_gnu=aarch64-linux-gnu-gcc
export CXX_aarch64_unknown_linux_gnu=aarch64-linux-gnu-g++
mkdir -p "$PDFCRAFT_KYLIN_WORK"
rustup target add aarch64-unknown-linux-gnu

git clone https://github.com/storytold/craft-i18n "$PDFCRAFT_KYLIN_WORK/craft-i18n"
git -C "$PDFCRAFT_KYLIN_WORK/craft-i18n" checkout --detach "$(cat craft-i18n.rev)"
git clone https://github.com/storytold/craft-fonts "$PDFCRAFT_KYLIN_WORK/craft-fonts"
git -C "$PDFCRAFT_KYLIN_WORK/craft-fonts" checkout --detach b076417b5880bd4154bd22f00695b1d28c6bea83
export CRAFT_I18N_DIR="$PDFCRAFT_KYLIN_WORK/craft-i18n" CRAFT_I18N_REQUIRED=1
export CRAFT_FONTS_DIR="$PDFCRAFT_KYLIN_WORK/craft-fonts" CRAFT_FONTS_REQUIRED=1
python3 packaging/kylin/merge-catalogs.py "$CRAFT_I18N_DIR"

for arch in amd64 arm64; do
  if [ "$arch" = amd64 ]; then target=x86_64-unknown-linux-gnu; else target=aarch64-unknown-linux-gnu; fi
  cargo build --release --locked --target "$target" -p pdfcraft -p pdfcraft-cli
  bash packaging/kylin/prepare-upstream-assets.sh "$arch"
  bash packaging/kylin/fetch-runtime.sh "$arch"
  bundle=$(bash packaging/kylin/build-package.sh "$arch" "$PWD/target/$target/release")
  archive="$(basename "$bundle").tar.gz"
  tar -C "$(dirname "$bundle")" -czf "$archive" "$(basename "$bundle")"
  sha256sum "$archive" > "$archive.sha256"
done
```

资源脚本从校验过的上游 AppImage 提取 OCR 模型、图标、许可证和资源。组包脚本使用重新编译的离线程序。运行库来自 Ubuntu 的签名归档，另含 Tesseract 及英文、简体中文和繁体中文的识别模型。

## 打包为单文件 DEB

取得上面的 `bundle` 目录后执行下面的命令。两种架构各执行一次，架构从包内的 ELF 文件和架构信息校验。DEB 依赖麒麟桌面基础系统的 Bash 与 Coreutils，图形库和 OCR 组件随包安装。

```bash
bash packaging/kylin/build-deb.sh "$bundle" 0.23.2-kylin3 "$PWD/dist"
```

DEB 使用稳定包名 `pdfcraft-kylin`。之后发布递增版本号的同架构 DEB 即可升级。打包使用 gzip，以兼容 2020 版的 dpkg 1.18。安装与卸载用法见 [DEB 安装说明](INSTALL-DEB-zh-CN.txt)。

## 发布离线更新

1. 递增 `PDFCRAFT_KYLIN_VERSION`。相同上游版本的后续包可用 `0.23.2-kylin3`，并相应调整 `PDFCRAFT_BUILD_LABEL`。上游版本变化时，替换资源脚本中的版本和 SHA-256，并重新验证两种架构。
2. 用上一个包安装并产生一份用户设置。复制新压缩包到断网测试机，解压后执行 `bash install.sh`，从应用菜单启动并核实版本、用户设置和本地文件均可使用。
3. 把两种压缩包及 SHA-256 文件放到自有发布页面或内网分发位置。安装器先检查新程序能否启动，再将 `current` 切换到新版，并拒绝降级。

验收至少覆盖三套目标镜像的安装、升级、启动、中文界面、打开与保存、渲染、批注、表单、合并与拆分、加密、OCR 和打印到 PDF。
