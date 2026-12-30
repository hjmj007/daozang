import 'package:flutter_test/flutter_test.dart';
import 'package:daozang/library.dart';
import 'package:daozang/pages.dart';
import 'dart:io';
import 'dart:typed_data';

void main() {
  prepareSqlite();
  final lib = Library('assets/library.sqlite');
  test('全部原文逐字节核验，精确关联', () {
    expect(lib.books.length, 1682);
    for (final b in lib.books) {
      expect(
        lib.blob(b.id, 'raw'),
        orderedEquals(File('../data/source/' + b.path).readAsBytesSync()),
      );
    }
    expect(
      lib.books.singleWhere((b) => b.title == '冲虚至德真经').cite,
      contains('15-001'),
    );
    expect(
      lib.books.where((b) => b.title == '道德经' && b.cite.isNotEmpty),
      isEmpty,
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
  test('检索对照', () {
    for (final q in ['無爲', '道，常 無為', '德', '冲虚至德真经']) {
      final watch = Stopwatch()..start();
      final hits = lib.query(q, '', false);
      print((q, hits.length, watch.elapsedMilliseconds));
      expect(hits, isNotEmpty);
      final terms = lib.terms(q);
      final byId = {for (final h in hits) h.id: h.count};
      for (final b in lib.books) {
        final s = lib.norm(lib.original(b.id));
        final count = terms.every(s.contains)
            ? terms.fold<int>(0, (a, w) => a + w.allMatches(s).length)
            : 0;
        expect(byId[b.id] ?? 0, count, reason: b.path);
      }
    }
  }, timeout: const Timeout(Duration(minutes: 12)));
  test('翻页和定位', () {
    final b = lib.books.singleWhere((b) => b.title == '冲虚至德真经');
    final raw = lib.original(b.id);
    for (final vert in [false, true]) {
      final grid = PageGrid(13, 24, vert);
      final pages = grid.offsets(raw);
      final result = StringBuffer();
      for (int j = 0; j < pages.length; j++) {
        grid.walk(
          raw.substring(pages[j], j + 1 < pages.length ? pages[j + 1] : null),
          (i, x, y, c) => result.write(raw[pages[j] + i]),
        );
      }
      expect(result.toString() == raw.replaceAll('\n', ''), true);
    }
    expect(lib.positions('道常無，爲而無不為', lib.terms('无为')).first, (2, 5));
  });
  test('输出两个实际PDF样本', () async {
    final b = lib.books.singleWhere((b) => b.title == '冲虚至德真经');
    for (final v in [false, true]) {
      final bytes = await composePdf((
        font: ByteData.sublistView(File('assets/serif.ttf').readAsBytesSync()),
        text: lib.convert(lib.original(b.id), v ? 1 : 0),
        title: lib.convert(b.title, v ? 1 : 0),
        cite: b.cite,
        vertical: v,
        size: 15.0,
        leading: 1.8,
        spacing: 1.0,
      ));
      expect(bytes.length, greaterThan(10000));
      File(
        '../reports/冲虚至德真经-' + (v ? '竖排' : '横排') + '.pdf',
      ).writeAsBytesSync(bytes);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
  tearDownAll(lib.close);
}
