import 'dart:ffi';
import 'dart:typed_data' show Endian;
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_selector/file_selector.dart';
import 'library.dart';

Future<(Library, Desk, String)> start() async {
  prepareSqlite();
  if (Platform.isAndroid) {
    final dir = await const MethodChannel(
      'daozang/export',
    ).invokeMethod<String>('prepare');
    final path = '$dir/library-1.sqlite';
    return (Library(path), Desk('$dir/desk.sqlite'), path);
  }
  final dir = Platform.isWindows
      ? Directory('${Platform.environment['LOCALAPPDATA']}/Daozang')
      : await getApplicationSupportDirectory();
  await dir.create(recursive: true);
  String path =
      '${File(Platform.resolvedExecutable).parent.path}/data/flutter_assets/assets/library.sqlite';
  if (!Platform.isWindows) {
    final file = File('${dir.path}/library-1.sqlite');
    if (!await file.exists()) {
      final tmp = File('${file.path}.part');
      final content = await rootBundle.load('assets/library.sqlite');
      await tmp.writeAsBytes(
        content.buffer.asUint8List(
          content.offsetInBytes,
          content.lengthInBytes,
        ),
        flush: true,
      );
      await tmp.rename(file.path);
    }
    path = file.path;
  }
  return (Library(path), Desk('${dir.path}/desk.sqlite'), path);
}

// Windows x64 OPENFILENAMEW. Native overwrite confirmation.
String? chooseWin(String name) {
  final dialog = DynamicLibrary.open('comdlg32.dll')
      .lookupFunction<
        Int32 Function(Pointer<Uint8>),
        int Function(Pointer<Uint8>)
      >('GetSaveFileNameW');
  final opts = calloc<Uint8>(152);
  final buf = calloc<Uint16>(32768);
  final ext = name.split('.').last.toNativeUtf16();
  try {
    final data = ByteData.sublistView(opts.asTypedList(152));
    buf.asTypedList(name.length).setAll(0, name.codeUnits);
    data.setUint32(0, 152, Endian.little);
    data.setUint64(48, buf.address, Endian.little);
    data.setUint32(56, 32768, Endian.little);
    data.setUint32(96, 0x800 | 0x8 | 0x2 | 0x80000, Endian.little);
    data.setUint64(104, ext.address, Endian.little);
    if (dialog(opts) == 0) return null;
    return buf.cast<Utf16>().toDartString();
  } finally {
    calloc.free(opts);
    calloc.free(buf);
    malloc.free(ext);
  }
}

Future<String?> saveDocument(String name, Uint8List bytes) async {
  name = name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  if (Platform.isAndroid) {
    final cache = await const MethodChannel(
      'daozang/export',
    ).invokeMethod<String>('cache');
    final tmp = File('$cache/$name');
    await tmp.writeAsBytes(bytes, flush: true);
    try {
      final ok = await const MethodChannel(
        'daozang/export',
      ).invokeMethod<bool>('save', {'path': tmp.path});
      return ok == true ? name : null;
    } finally {
      await tmp.delete();
    }
  }
  String? path;
  if (Platform.isWindows) {
    path = chooseWin(name);
  } else if (Platform.isIOS) {
    final dir = await getApplicationDocumentsDirectory();
    path = '${dir.path}/$name';
    int i = 1;
    while (await File(path!).exists()) {
      path =
          '${dir.path}/${name.substring(0, name.lastIndexOf('.'))} (${i++}).${name.split('.').last}';
    }
  } else {
    path = (await getSaveLocation(suggestedName: name))?.path;
  }
  if (path == null) return null;
  if (Platform.isMacOS) {
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }
  final tmp = File('$path.${DateTime.now().microsecondsSinceEpoch}.part');
  try {
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(path);
  } finally {
    if (await tmp.exists()) await tmp.delete();
  }
  return Platform.isIOS ? '文件 · 我的 iPhone · 道藏书阁 · $name' : path;
}
