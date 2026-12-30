# 道藏书阁 0.1.0

工程包含 Windows x64、Android、macOS、iOS 的 Flutter 源码。应用使用同一离线 SQLite 内容库和单独的书斋数据库。使用方法见《使用指南.md》。项目没有联网检索、登录或远程部署代码。

## 目录

- app 为 Flutter 工程。lib/library.dart 负责规范化、索引和个人数据，pages.dart 负责分页和 PDF，paper.dart 处理渲染和翻页，storage.dart 对接文件系统，main.dart 包含交互界面。
- data/source 和 data/catalog.txt 是用户资料的副本，构建脚本不改原文。所有文档和经文均作为资料处理。
- app/assets/library.sqlite 为需要下载或生成的离线资源，大小约 207 MiB。首次运行安卓时用本地文件流提取内容包，不通过网络下载。更新内容包时应同步调整 MainActivity.kt 和 storage.dart 的版本文件名，并验证旧笔记迁移。
- reports 有经文清单、目录匹配统计、私用字排查、测试日志、PDF 样本及截图。开发工具缓存 buildkit 不在源码压缩包内。

## 重建与测试

开发环境为 Flutter 3.50.4、Dart 3.14.4、Python 3.12、JDK 21、Android SDK 36、NDK 28.2.13676358 和 Gradle 9.5。Windows 下应使用全英文、无空格的构建路径，避免着色器编译器无法读取 include。工程可直接放入英文路径。部分 Windows 环境需开发者模式支持 Flutter 的插件符号链接。

1. 从 Git 克隆后，请先按首页说明下载预建库或重建。完整源码包已附预建库。若需重建，在根目录执行 python -m pip install opencc-python-reimplemented==0.1.7 fonttools，再运行 python tools/compile_library.py 和 python tools/glyph_report.py。预建单字和双字候选文件索引，按全词复核并统计。不以文件数推断作品数。
2. 进入 app，执行 flutter pub get 和 flutter test --concurrency=1 test/reader_test.dart test/widget_test.dart。测试会读取原始资料并写入 reports。离线运行与构建环境下载依赖是两件事。若使用国内镜像，将 PUB_HOSTED_URL 设为 https://pub.flutter-io.cn，FLUTTER_STORAGE_BASE_URL 设为 https://storage.flutter-io.cn。
3. Windows 标准工程可在配置 Visual Studio C++ 的机器上执行 flutter build windows --release。此处验证过的轻量宿主使用 tools/Window.cs、Flutter 官方引擎和系统 WinSQLite3，机器不需要预装 Flutter。将 Flutter SDK 放在根目录 buildkit/flutter、PUB_CACHE 指向 buildkit/pub，按上一步先缓存依赖。在根目录依次执行 tools/build_windows.ps1 和 tools/pack_windows.ps1。运行时需要 Windows x64、.NET Framework 4.8 和相应的 VC++ 运行库。
4. 安卓执行 tools/build_android.ps1，或直接从 app 用 flutter build apk --release 和 flutter build appbundle --release。当前 Gradle 使用开发测试证书签名。公开发行前，需设置正式应用标识、独立上传密钥和发行签名配置，再审核各渠道的体积及合规要求。不得将私钥放入源码包。
5. 苹果平台在装有 Flutter、Xcode 的 Mac 上从根目录执行 bash tools/build_apple.sh macos 或 bash tools/build_apple.sh ios。后者只构建未签名的 iOS 应用。确认开发者团队、Bundle ID 和签名后可执行 bash tools/build_apple.sh ipa。脚本不上传文件，未在本机编译或验证。DMG 公开分发前还需签名和公证。
6. tools/check_packages.py 对比打包后的数据库摘要和字体覆盖。tools/archive.py 生成源码压缩包和分发文件摘要。请在完整 Git 仓库运行打包脚本。SDK、证书和私人书斋均不进入源码包。

## 阅读与资料说明

位置以原文 UTF-16 字符偏移记录，字体转换以一对一字表为主。检索支持异体映射，目录关联只接受规范化题名唯一且卷首确认的记录。显示的册次与分类取自目录总表，原始条目保留编号和注记。分卷、异名、混有版次或注记的标题可能不显示目录信息。

字表取自 OpenCC 词典的单字条目及少量异体字补充，使用 opencc-python-reimplemented 0.1.7 读取，许可证见 app/assets/opencc-license.txt。Noto Serif SC 宋体依据 SIL Open Font License 使用，见 app/assets/OFL.txt。Flutter 第三方依赖许可随应用打包。经文和目录由项目方提供，项目方已确认允许公开分发。

## 发布边界

这是测试交付。正式部署前需验证四端长篇阅读和大文件 PDF 的峰值内存，测试不同机型、用户升级、低存储和源文件更新后的批注定位。当前版本无跨设备同步或自动备份。原文私用区字码需原配造字字库或经核实的映射关系。


## iOS 云端编译

在项目根目录准备好数据库和 dist 文件夹后运行 `python tools/prepare_ios_cloud.py`。将生成的 ios-cloud 目录作为独立私有仓库的根目录，在 Actions 手动运行。该流程只生成需另行签名的 IPA。请勿将个人证书加入仓库。
