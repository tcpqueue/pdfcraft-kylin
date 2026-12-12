PdfCraft 0.23.2 银河麒麟离线版

  amd64 包适用于银河麒麟 V10 2020 版 x86_64 和 V10 SP1 2503 x86_64。
  arm64 包适用于银河麒麟 V10 SP1 2503 ARM64（aarch64）。
  可运行 uname -m 确认内网机架构。

  首次安装或离线升级时，把对应 .tar.gz 拷到麒麟机器，在本机解压整个
  压缩包，用日常桌面账号在解压目录中运行 bash install.sh。
  安装和升级无需联网、sudo、apt 或 FUSE。建议预留至少 2 GB 空间，
  供压缩包、解压文件和安装文件使用。升级时还会保留前一个版本目录。
  安装完成后在应用菜单搜索 PdfCraft。

  终端入口默认在 ~/.local/share/pdfcraft-kylin/current/pdfcraft。
  同目录的 pdfcraft-cli 提供命令行功能。卸载时在任一离线包解压目录
  运行 bash install.sh --uninstall。卸载保留 PDF 和用户设置。

  此版移除了启动检查、手动在线更新、打开官方网页、社区和 PDF 中的
  网页或邮箱链接。PDF 内部和本机 PDF 之间的跳转仍可使用。
  打印到 PDF 可离线使用，物理打印限本机直连队列。
  内置 OCR 模型、Tesseract 和简体中文、繁体中文、英文语言数据均在包内。
  Office 转 PDF 需要本机另有可用的 LibreOffice。
  图形界面使用 Mesa 软件渲染，复杂 PDF 可能占用较多 CPU。

  适配源码和后续发布由 tcpqueue/pdfcraft-kylin 维护。
  https://github.com/tcpqueue/pdfcraft-kylin
  底层软件基于 storytold/pdfcraft v0.23.2，许可证位于
  app/usr/share/doc/pdfcraft。Ubuntu 运行库、Tesseract 包和语言数据的
  版本、原始 DEB 校验值和许可证位于 app/licenses/ubuntu。
