# 生成图解使用手册

成品在 [docs](../docs)。手册涵盖 0.1.0 的 Windows 和 Android 操作，包含 11 张截图。原始 Flutter 截图保存在 shots，安卓模拟器截图在 reports。

在项目根目录建立 dist 文件夹，安装 Python 3.12 与 python-docx，执行 `python manual/compose.py` 生成 Word 版。在装有 Microsoft Word 的 Windows 上从项目根目录运行 `.\manual\render.ps1` 导出 PDF。重新排版后请核对第 2 页的索引和页码。

需要复拍时，先准备离线数据库，再临时将 manual_shots_test.dart 放入 app/test，从 app 运行 `flutter test test/manual_shots_test.dart`。示例使用内存书斋，不需要真实读者数据。
