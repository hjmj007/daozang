import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:daozang/main.dart';
import 'package:daozang/library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  prepareSqlite();
  final lib = Library('assets/library.sqlite');
  final desk = Desk(':memory:');
  testWidgets('书库、阅读、批注、续读、夜间、导出与书斋', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1152, 810);
    final key = GlobalKey();
    await t.runAsync(() async {
      final song = FontLoader('Song')
        ..addFont(rootBundle.load('assets/serif.ttf'));
      await song.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Cabinet(lib, desk, 'assets/library.sqlite'),
      ),
    );
    await t.pumpAndSettle();
    Future<void> shot(String name) async {
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio:2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '../manual/shots/$name.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    Future<void> tap(String label) async {
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
    }

    await shot('desktop');
    await tap('01正统道藏洞神部-369部');
    await t.enterText(find.byType(TextField).first, '冲虚至德真经');
    await t.pumpAndSettle();
    await shot('filter');
    await tap('正统道藏洞神部本文类-冲虚至德真经-周-列御寇.txt');
    await shot('reading');
    t.view.physicalSize = const Size(390, 844);
    await t.pumpAndSettle();
    await shot('phone');
    await t.tap(find.byTooltip('下一页'));
    await t.pumpAndSettle();
    final position = desk.all('阅读历史').first['endpos'];
    expect(position, greaterThan(0));
    await tap('收藏');
    await tap('书签');
    await tap('批注');
    await tap('划线');
    await tap('批注');
    await t.enterText(find.byType(TextField).last, '复读时对照本段和上一段。');
    await shot('note');
    await tap('保存笔记');
    expect(desk.all('笔记').length, 1);
    await t.tap(find.byTooltip('排版设置'));
    await t.pumpAndSettle();
    await tap('繁体');
    await tap('竖排');
    await shot('settings');
    await tap('完成');
    await shot('vertical');
    await tap('夜间');
    await shot('night');
    await tap('日间');
    await tap('书斋');
    await tap('笔记');
    await shot('study');
    expect(find.textContaining('复读时对照本段和上一段。'), findsOneWidget);
    await t.tap(find.textContaining('复读时对照本段和上一段。'));
    await t.pumpAndSettle();
    await tap('导出');
    await tap('传统竖排');
    await tap('繁体');
    await shot('export');
    await tap('原文 TXT');
    await shot('txt');
    await tap('藏书');
    await t.pumpAndSettle();
    await tap('检索');
    await shot('find');
    await t.enterText(find.byType(TextField).first,'无为');
    final button=find.widgetWithText(FilledButton,'检索');
    await t.runAsync(() async {t.widget<FilledButton>(button).onPressed!();});
    for(int i=0;i<600;i++){
      await t.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:50)));
      await t.pump(const Duration(milliseconds:50));
      if(find.textContaining('821 个文件').evaluate().isNotEmpty)break;
    }
    debugPrint(t.widgetList<Text>(find.byType(Text)).take(12).map((x)=>x.data).join(' '));
    expect(find.textContaining('821 个文件'),findsOneWidget);
    await shot('search');
    await t.tap(find.byType(ListTile).first);await t.pumpAndSettle();
    expect(find.byTooltip('下个结果'),findsOneWidget);
    await t.tap(find.byTooltip('下个结果'));await t.pumpAndSettle();
    await shot('hit');
    expect(t.takeException(), isNull);
  });
}
