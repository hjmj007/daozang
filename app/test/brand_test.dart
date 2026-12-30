import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('应用图标资源', () async {
    final font = FontLoader('Song')
      ..addFont(rootBundle.load('assets/serif.ttf'));
    await font.load();
    Future<Uint8List> icon(int size) async {
      final record = ui.PictureRecorder();
      final c = ui.Canvas(record);
      c.scale(size / 512);
      c.drawColor(const ui.Color(0xff143e37), ui.BlendMode.src);
      final gold = ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = const ui.Color(0xffe7ce94);
      c.drawRect(const ui.Rect.fromLTWH(53, 53, 406, 406), gold);
      c.drawRect(
        const ui.Rect.fromLTWH(68, 68, 376, 376),
        gold..strokeWidth = 2,
      );
      final b =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(
                fontFamily: 'Song',
                fontSize: 314,
                textAlign: ui.TextAlign.center,
              ),
            )
            ..pushStyle(
              ui.TextStyle(
                color: const ui.Color(0xfffff2cc),
                fontWeight: ui.FontWeight.w700,
              ),
            )
            ..addText('道');
      final text = b.build()..layout(const ui.ParagraphConstraints(width: 512));
      c.drawParagraph(text, ui.Offset(0, (512 - text.height) / 2 - 8));
      c.drawCircle(
        const ui.Offset(416, 414),
        31,
        ui.Paint()..color = const ui.Color(0xffbd4730),
      );
      final im = await record.endRecording().toImage(size, size);
      final bytes = (await im.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
      im.dispose();
      return bytes;
    }

    for (final e in {
      'm': 48,
      'h': 72,
      'xh': 96,
      'xxh': 144,
      'xxxh': 192,
    }.entries) {
      File(
        'android/app/src/main/res/mipmap-${e.key}dpi/ic_launcher.png',
      ).writeAsBytesSync(await icon(e.value));
    }
    for (final platform in ['ios', 'macos']) {
      final folder = '$platform/Runner/Assets.xcassets/AppIcon.appiconset';
      for (final row in jsonDecode(
        File('$folder/Contents.json').readAsStringSync(),
      )['images']) {
        if (row['filename'] == null) continue;
        int pixels =
            (double.parse(row['size'].split('x').first) *
                    int.parse(row['scale'][0]))
                .round();
        File('$folder/${row["filename"]}').writeAsBytesSync(await icon(pixels));
      }
    }
    final data = await icon(256);
    final header = ByteData(22)
      ..setUint16(2, 1, Endian.little)
      ..setUint16(4, 1, Endian.little)
      ..setUint16(10, 1, Endian.little)
      ..setUint16(12, 32, Endian.little)
      ..setUint32(14, data.length, Endian.little)
      ..setUint32(18, 22, Endian.little);
    File(
      'windows/runner/resources/app_icon.ico',
    ).writeAsBytesSync([...header.buffer.asUint8List(), ...data]);
  });
}
