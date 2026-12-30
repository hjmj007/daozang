import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'dart:math' as math;

class PageGrid {
  final int columns, rows;
  final bool vertical;
  const PageGrid(this.columns, this.rows, this.vertical);
  int get width => vertical ? rows : columns;
  int get depth => vertical ? columns : rows;
  List<int> offsets(String text) {
    final starts = <int>[0];
    int line = 0, col = 0;
    for (int i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      if (c == 10) {
        if (col > 0 || line == 0) line++;
        col = 0;
      } else {
        if (col >= width) {
          line++;
          col = 0;
        }
        if (line >= depth) {
          starts.add(i);
          line = 0;
        }
        col++;
        if (c >= 0xd800 && c <= 0xdbff && i + 1 < text.length) i++;
      }
      if (line >= depth && i + 1 < text.length) {
        starts.add(i + 1);
        line = 0;
      }
    }
    return starts;
  }

  void walk(String text, void Function(int, int, int, String) paint) {
    int line = 0, col = 0;
    for (int i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      if (c == 10) {
        if (col > 0 || line == 0) line++;
        col = 0;
        continue;
      }
      if (col >= width) {
        line++;
        col = 0;
      }
      if (line >= depth) break;
      int len = c >= 0xd800 && c <= 0xdbff && i + 1 < text.length ? 2 : 1;
      String ch = text.substring(i, i + len);
      if (vertical)
        ch =
            const {
              '（': '︵',
              '）': '︶',
              '《': '︽',
              '》': '︾',
              '「': '﹁',
              '」': '﹂',
              '『': '﹃',
              '』': '﹄',
              '—': '︱',
            }[ch] ??
            ch;
      paint(i, vertical ? columns - 1 - line : col, vertical ? col : line, ch);
      i += len - 1;
      col++;
    }
  }
}

int pageFor(List<int> pages, int offset) {
  int lo = 0, hi = pages.length;
  while (lo + 1 < hi) {
    int m = (lo + hi) ~/ 2;
    if (pages[m] <= offset) {
      lo = m;
    } else {
      hi = m;
    }
  }
  return lo;
}

Future<Uint8List> composePdf(
  ({
    ByteData font,
    String text,
    String title,
    String cite,
    bool vertical,
    double size,
    double leading,
    double spacing,
  })
  args,
) async {
  final doc = PdfDocument();
  final font = PdfTtfFont(doc, args.font);
  final size = args.size,
      step = size + args.spacing,
      line = size * args.leading;
  final dx = args.vertical ? line : step, dy = args.vertical ? step : line;
  final grid = PageGrid((480 / dx).floor(), (686 / dy).floor(), args.vertical);
  final offsets = grid.offsets(args.text);
  PdfGraphics sheet() {
    final g = PdfPage(doc, pageFormat: PdfPageFormat.a4).getGraphics();
    g.setStrokeColor(PdfColor.fromHex('#34584E'));
    g.drawRect(39, 45, 517, 752);
    g.strokePath();
    if (args.vertical) {
      g.drawRect(42, 48, 511, 746);
      g.strokePath();
    }
    g.setColor(PdfColor.fromHex('#203A34'));
    return g;
  }

  final cover = sheet();
  cover.drawString(font, 15, '道  藏  书  阁', 253, 730);
  final name = args.title;
  int group = args.vertical ? 16 : 14;
  for (int i = 0; i < name.length; i++) {
    final n = math.min(group, name.length - (i ~/ group) * group);
    cover.drawString(
      font,
      29,
      name[i],
      args.vertical
          ? 283 + (((name.length - 1) ~/ group) / 2 - i ~/ group) * 48
          : 282 + (i % group - (n - 1) / 2) * 33,
      args.vertical
          ? 450 + ((n - 1) / 2 - i % group) * 33
          : 468 - (i ~/ group) * 51,
    );
  }
  if (args.cite.isNotEmpty) {
    for (int i = 0; i < args.cite.length; i += 43) {
      cover.drawString(
        font,
        10,
        args.cite.substring(i, math.min(i + 43, args.cite.length)),
        65,
        130 - (i ~/ 43) * 17,
      );
    }
  }
  for (int p = 0; p < offsets.length; p++) {
    final g = sheet();
    g.drawString(
      font,
      10,
      name.substring(0, math.min(45, name.length)),
      58,
      768,
    );
    g.drawString(font, 10, '${p + 1} / ${offsets.length}', 277, 22);
    final t = args.text.substring(
      offsets[p],
      p + 1 < offsets.length ? offsets[p + 1] : null,
    );
    grid.walk(t, (i, x, y, c) {
      if (c.trim().isNotEmpty)
        g.drawString(font, size, c, 57 + x * dx, 742 - size - y * dy);
    });
  }
  return doc.save();
}
