# 道藏书阁 · Daozang

面向公众的免费离线道藏阅读器。按原始目录浏览 1,682 个经文文件，检索原句、对照《中华道藏》目录、批注并导出 PDF 或原文 TXT。无需注册，阅读记录保存在本机。

**[下载 0.1.0 试用版](https://github.com/hjmj007/daozang/releases/tag/v0.1.0)　·　[图解手册 PDF](docs/道藏书阁图解使用手册.pdf)　·　[可编辑 Word 手册](docs/道藏书阁图解使用手册.docx)　·　[使用指南](使用指南.md)**

![电脑端书库与原始分类](manual/shots/desktop.png)

## 先查一句经文

1. 进入「检索」，选择「全文」和「全部文件夹」，输入“无为”。本版会找到 821 个文件中的 15,363 处用例。
2. 打开结果，用上下箭头切换命中位置。在正文中间轻点，切换简体、繁体、原文和横竖排，也可以调整字号、行距和字距。
3. 横排向左滑、竖排向右滑即可翻到下一页。长按原句可划线或保存笔记，在「书斋」找回阅读位置。换机或卸载前请备份重要记录。

<p align="center">
  <img src="manual/shots/search.png" width="23%" alt="全文检索">
  <img src="manual/shots/vertical.png" width="23%" alt="繁体竖排">
  <img src="manual/shots/note.png" width="23%" alt="原句批注">
  <img src="manual/shots/export.png" width="23%" alt="导出预览">
</p>

## 选择平台

从 [Releases](https://github.com/hjmj007/daozang/releases) 下载相应文件，可对照同页的 `SHA256SUMS.txt` 校验。应用已包含离线书库。

| 平台 | 下载文件 | 使用条件 |
| --- | --- | --- |
| Windows x64 | [安装版](https://github.com/hjmj007/daozang/releases/download/v0.1.0/Daozang-Setup.exe) · [便携版](https://github.com/hjmj007/daozang/releases/download/v0.1.0/Daozang-Windows-x64.zip) | 未做发布者签名。便携版完整解压后运行 Daozang.exe |
| Android 7.0+ | [测试 APK](https://github.com/hjmj007/daozang/releases/download/v0.1.0/Daozang-Android-test.apk) | 测试签名，建议预留 1 GB。AAB 供开发者使用 |
| iPhone iOS 15+ | [未签名 IPA](https://github.com/hjmj007/daozang/releases/download/v0.1.0/Daozang-unsigned.ipa) | 需另行签名才能安装，尚未进行真机测试 |
| macOS | [工程源码](app/macos) | 需在 Mac 上用 Xcode 构建，尚未验证 |

## 资料与检索

- [原始经文](data/source)保留九个分类、文件名和原始编码。1,681 个文件使用 GB18030，1 个使用 UTF-16。文件数与独立作品数可能不同。
- [目录](data/catalog.txt)含 1,437 个编号条目。仅当规范化题名唯一且卷首确认时显示著录，已关联 865 个文件。其余仍可正常检索和阅读。[匹配明细](reports/经文清单.csv)
- 输入连续词句可查原句，多个词用空格隔开时要求在同一文件出现。检索忽略标点并归并简繁及部分异体字。用于校勘时请核对原文。
- 440 个文件中存在私用区造字，可能出现方框或空白。请参考[缺字清单](reports/私用字排查.csv)，不要根据字形猜改。
- PDF 提供跟随阅读、现代横排、传统竖排三种版式。示例见[横排](reports/冲虚至德真经-横排.pdf)与[竖排](reports/冲虚至德真经-竖排.pdf)。

## 从源码运行

推荐使用 [含数据库的完整源码包](https://github.com/hjmj007/daozang/releases/download/v0.1.0/Daozang-Source.zip)。从 Git 克隆或下载 GitHub 自动生成的源码时，先在项目根目录用 Python 3.12 重建数据库。

```sh
python -m pip install opencc-python-reimplemented==0.1.7 fonttools
python tools/compile_library.py
python tools/glyph_report.py
```

已有 `app/assets/library.sqlite` 可直接使用 Flutter 3.50.4 进行测试和构建。

```sh
cd app
flutter pub get
flutter test --concurrency=1 test/reader_test.dart test/widget_test.dart
flutter run
```

详见[构建说明](BUILD.md)、[验收记录](reports/验收记录.md)和[文档制作方法](manual/README.md)。

## 贡献与许可

欢迎通过 [Issues](https://github.com/hjmj007/daozang/issues) 反馈。经文问题请附相对路径、原句和可靠版本依据，软件问题请提供平台、版本、操作步骤和期望结果。请勿上传个人书斋、账号信息或签名文件。

本项目原创程序和原创文档采用 [MIT 许可](LICENSE)。经文、目录、字体、字表和第三方组件的授权范围见[资料及第三方声明](NOTICE.md)。
