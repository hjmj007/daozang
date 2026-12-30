import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'library.dart';
import 'pages.dart';
import 'paper.dart';
import 'storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(child: CircularProgressIndicator(color: jade)),
      ),
    ),
  );
  start().then((data) => runApp(Cabinet(data.$1, data.$2, data.$3))).catchError(
    (Object e) {
      runApp(
        MaterialApp(
          home: Scaffold(
            body: Center(child: SelectableText('书库启动失败，请检查安装文件与可用空间。\n$e')),
          ),
        ),
      );
    },
  );
}

const labels = ['藏书', '检索', '阅读', '导出', '书斋'];
const icons = [
  Icons.auto_stories_outlined,
  Icons.search,
  Icons.menu_book_outlined,
  Icons.file_download_outlined,
  Icons.bookmarks_outlined,
];
const kinds = ['阅读历史', '收藏', '书签', '划线', '笔记'];

class Cabinet extends StatefulWidget {
  final Library lib;
  final Desk desk;
  final String file;
  const Cabinet(this.lib, this.desk, this.file, {super.key});
  @override
  State<Cabinet> createState() => _State();
}

class _State extends State<Cabinet> {
  Library get lib => widget.lib;
  Desk get desk => widget.desk;
  final messenger = GlobalKey<ScaffoldMessengerState>();
  final navigator = GlobalKey<NavigatorState>();
  final query = TextEditingController();
  final bookFilter = TextEditingController();
  late final folders = lib.books
      .map((b) => b.path.split('/').first)
      .toSet()
      .toList();
  int tab = 0, from = 0, kind = 0, script = 0, layout = 0, pdfScript = 0;
  String folder = '',
      searchFolder = '',
      filter = '',
      raw = '',
      converted = '',
      searched = '';
  bool night = false,
      vertical = false,
      busy = false,
      exporting = false,
      titleOnly = false,
      txt = false,
      forward = true,
      cover = false;
  int anchor = 0, current = 0, hitIndex = 0;
  double size = 21, leading = 1.85, space = 1;
  Book? book;
  List<int> pages = [0];
  List<Hit>? results;
  List<(int, int)> matches = [];
  String gridKey = '';
  Color get paper => night ? const Color(0xff202a27) : ivory;
  Color get ink => night ? const Color(0xffe4ddca) : const Color(0xff203932);
  Color get red => night ? const Color(0xfff7a38a) : seal;
  @override
  void initState() {
    super.initState();
    night = desk.read('night') == 'true';
    vertical = desk.read('vertical') == 'true';
    script = int.tryParse(desk.read('script') ?? '') ?? 0;
    size = double.tryParse(desk.read('size') ?? '') ?? size;
    leading = double.tryParse(desk.read('leading') ?? '') ?? leading;
    space = double.tryParse(desk.read('space') ?? '') ?? space;
  }

  @override
  void dispose() {
    query.dispose();
    bookFilter.dispose();
    super.dispose();
  }

  void notify(String t) {
    messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t)));
  }

  void route(int i) {
    if ((i == 2 || i == 3) && book == null) {
      final last = desk.all(kinds[0]).firstOrNull;
      final b = lib.books.where((x) => x.path == last?['path']).firstOrNull;
      if (b == null) {
        notify('请先从藏书或检索中打开一部经文');
        return;
      }
      openBook(b);
    }
    setState(() {
      tab = i;
    });
  }

  void openBook(Book b, {int? at, String q = ''}) {
    final text = lib.original(b.id);
    final found = q.isEmpty
        ? <(int, int)>[]
        : lib.positions(text, lib.terms(q));
    final last = desk.all(kinds[0], b.path).firstOrNull;
    setState(() {
      if (tab != 2 && tab != 3) from = tab;
      book = b;
      raw = text;
      converted = lib.convert(raw, script);
      anchor = (at ?? found.firstOrNull?.$1 ?? last?['endpos'] as int? ?? 0)
          .clamp(0, raw.length);
      matches = found;
      hitIndex = 0;
      tab = 2;
      gridKey = '';
      layout = pdfScript = 0;
      cover = txt = false;
    });
    remember();
  }

  void remember() {
    desk.put(
      kinds[0],
      book!.path,
      0,
      end: anchor,
      text: raw.substring(anchor, math.min(anchor + 36, raw.length)).trim(),
    );
  }

  void turn(int n) {
    if (n < 0 || n >= pages.length || n == current) return;
    setState(() {
      forward = n > current;
      anchor = pages[n];
      current = n;
    });
    remember();
  }

  void jump(int step) {
    setState(() {
      hitIndex = (hitIndex + step) % matches.length;
      anchor = matches[hitIndex].$1;
      forward = step > 0;
    });
    remember();
  }

  Future<void> search() async {
    if (busy) return;
    final q = query.text.trim();
    if (lib.terms(q).isEmpty) {
      notify('请填写经名或原文关键词');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      results = null;
      searched = q;
    });
    try {
      final hits = await compute(searchLibrary, (
        widget.file,
        q,
        searchFolder,
        titleOnly,
      ));
      if (mounted)
        setState(() {
          results = hits;
        });
    } catch (e) {
      notify('检索出错 $e');
    } finally {
      if (mounted)
        setState(() {
          busy = false;
        });
    }
  }

  Widget title(String text, {double font = 22}) => Text(
    text,
    style: TextStyle(
      fontFamily: 'Song',
      fontSize: font,
      color: ink,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.5,
    ),
  );
  Widget small(String s) => Text(
    s,
    style: TextStyle(
      color: ink.withValues(alpha: .76),
      fontSize: 13,
      height: 1.55,
    ),
  );
  Widget action(
    String name,
    VoidCallback? fn, {
    bool on = false,
    IconData? icon,
  }) => TextButton.icon(
    onPressed: fn,
    style: TextButton.styleFrom(
      backgroundColor: on ? jade : Colors.transparent,
      foregroundColor: on ? ivory : ink,
      minimumSize: const Size(38, 42),
      padding: const EdgeInsets.symmetric(horizontal: 9),
    ),
    icon: icon == null ? null : Icon(icon, size: 18),
    label: Text(name),
  );
  Widget choices(List<String> names, int value, ValueChanged<int> change) =>
      Wrap(
        spacing: 4,
        runSpacing: 3,
        children: [
          for (int i = 0; i < names.length; i++)
            action(names[i], () => change(i), on: value == i),
        ],
      );
  Widget banner() => Container(
    decoration: BoxDecoration(
      color: night ? const Color(0xff33443e) : const Color(0xffeee8d6),
      borderRadius: BorderRadius.circular(5),
    ),
    clipBehavior: Clip.antiAlias,
    child: CustomPaint(
      painter: Mountains(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '典 籍 阅 览    /    全 藏 离 线',
              style: TextStyle(color: red, fontSize: 12, letterSpacing: 1.7),
            ),
            const SizedBox(height: 8),
            title('道藏书阁', font: 30),
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: jade,
                    foregroundColor: ivory,
                  ),
                  onPressed: () => route(1),
                  icon: const Icon(Icons.search, size: 18),
                  label: const Text('检索经文'),
                ),
                if (desk.all(kinds[0]).isNotEmpty)
                  action('续读', () => route(2), icon: Icons.history),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  Widget shelves() {
    final items = folder.isEmpty
        ? folders
        : lib.books
              .where(
                (b) =>
                    b.path.startsWith(folder) &&
                    lib.norm(b.path.split('/').last).contains(lib.norm(filter)),
              )
              .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (folder.isEmpty) ...[
          banner(),
          const SizedBox(height: 14),
          small('1.道藏TXT1689部   /   ${lib.books.length} 个文件'),
        ] else ...[
          action(
            folder,
            () => setState(() {
              folder = filter = '';
              bookFilter.clear();
            }),
            icon: Icons.arrow_back,
          ),
          TextField(
            controller: bookFilter,
            onChanged: (t) => setState(() => filter = t),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.filter_list),
              hintText: '在此文件夹筛选文件名',
            ),
          ),
        ],
        const SizedBox(height: 6),
        Expanded(
          child: ListView.separated(
            key: PageStorageKey('s$folder$filter'),
            itemCount: items.length,
            separatorBuilder: (_, i) => const Divider(height: 1),
            itemBuilder: (context, i) {
              if (folder.isEmpty)
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: Icon(Icons.folder_outlined, color: red),
                  title: Text(folders[i]),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() => folder = folders[i]),
                );
              final b = items[i] as Book;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(Icons.menu_book_outlined, color: red),
                title: Text(b.path.split('/').last),
                subtitle: b.cite.isEmpty ? null : small(b.cite),
                onTap: () => openBook(b),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget excerpt(String snippet) {
    final pattern = RegExp(lib.terms(searched).map(RegExp.escape).join('|'));
    int offset = 0;
    final spans = <TextSpan>[];
    for (final m in pattern.allMatches(snippet)) {
      spans.add(TextSpan(text: snippet.substring(offset, m.start)));
      spans.add(
        TextSpan(
          text: m[0],
          style: TextStyle(
            color: red,
            fontWeight: FontWeight.bold,
            backgroundColor: red.withValues(alpha: .11),
          ),
        ),
      );
      offset = m.end;
    }
    spans.add(TextSpan(text: snippet.substring(offset)));
    return Text.rich(TextSpan(children: spans));
  }

  Widget find() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: query,
                onSubmitted: (_) => search(),
                decoration: const InputDecoration(
                  hintText: '多个词以空格分隔',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            FilledButton(
              onPressed: busy ? null : search,
              child: const Text('检索'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            choices(['全文', '经名'], titleOnly ? 1 : 0, (i) {
              if (!busy)
                setState(() {
                  titleOnly = i == 1;
                  results = null;
                });
            }),
            SizedBox(
              width: 245,
              child: DropdownButton<String>(
                isExpanded: true,
                value: searchFolder,
                items: [
                  for (final x in ['', ...folders])
                    DropdownMenuItem(
                      value: x,
                      child: Text(
                        x.isEmpty ? '全部文件夹' : x,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (x) => setState(() {
                        searchFolder = x!;
                        results = null;
                      }),
              ),
            ),
          ],
        ),
        if (busy)
          const LinearProgressIndicator()
        else if (results == null) ...[
          const SizedBox(height: 20),
          small('简繁互通 · 兼容异体 · 忽略标点 · 多词同时出现'),
          const SizedBox(height: 8),
          Wrap(
            children: [
              for (final x in ['无为', '自然 清静', '冲虚至德真经'])
                action(x, () {
                  query.text = x;
                  search();
                }),
            ],
          ),
        ] else ...[
          small(
            '「$searched」  ${results!.length} 个文件  ·  ${results!.fold<int>(0, (v, h) => v + h.count)} 处命中',
          ),
          Expanded(
            child: ListView.builder(
              key: PageStorageKey('q$searched$titleOnly$searchFolder'),
              itemCount: results!.length,
              itemBuilder: (_, i) {
                final h = results![i], b = lib.books[h.id];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: title(b.title, font: 18),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      small(b.path),
                      if (h.counts.isNotEmpty) small(h.counts),
                      if (!titleOnly) excerpt('…${h.snippet}…'),
                    ],
                  ),
                  trailing: Text('${h.count} 处', style: TextStyle(color: red)),
                  onTap: () => openBook(
                    b,
                    q: titleOnly ? '' : searched,
                    at: titleOnly ? 0 : null,
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  void prefs() {
    for (final e in {
      'script': script,
      'vertical': vertical,
      'size': size,
      'leading': leading,
      'space': space,
      'night': night,
    }.entries) {
      desk.save(e.key, e.value.toString());
    }
  }

  void settings() {
    showModalBottomSheet<void>(
      context: navigator.currentContext!,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          void change(VoidCallback fn) {
            setState(fn);
            refresh(() {});
            prefs();
          }

          Widget slider(
            String name,
            double value,
            double min,
            double max,
            int steps,
            ValueChanged<double> update,
          ) => Row(
            children: [
              Text(name),
              Expanded(
                child: Slider(
                  value: value,
                  min: min,
                  max: max,
                  divisions: steps,
                  onChanged: (d) => change(() => update(d)),
                ),
              ),
              Text(value.toStringAsFixed(1)),
            ],
          );
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      title('阅读设置'),
                      const Spacer(),
                      action('完成', () => Navigator.pop(ctx)),
                    ],
                  ),
                  choices(
                    ['简体', '繁体', '原文'],
                    script,
                    (i) => change(() {
                      script = i;
                      converted = lib.convert(raw, i);
                    }),
                  ),
                  choices(
                    ['横排', '竖排'],
                    vertical ? 1 : 0,
                    (i) => change(() => vertical = i == 1),
                  ),
                  slider('字号', size, 15, 36, 21, (d) => size = d),
                  slider('行距', leading, 1.3, 2.5, 24, (d) => leading = d),
                  slider('字距', space, 0, 6, 12, (d) => space = d),
                  small('道法自然　上善若水'),
                  action(
                    night ? '日间阅读' : '夜间阅读',
                    () => change(() => night = !night),
                    icon: Icons.nights_stay_outlined,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  bool exists(int k, int pos) =>
      desk.all(kinds[k], book!.path).any((r) => r['pos'] == pos);
  void toggle(int k, int pos, int end) {
    final path = book!.path;
    setState(() {
      if (exists(k, pos)) {
        desk.remove(kinds[k], path, pos);
      } else {
        desk.put(
          kinds[k],
          path,
          pos,
          end: end,
          text: raw.substring(pos, math.min(end, pos + 85)).trim(),
        );
      }
    });
  }

  Future<void> annotate(int pos) async {
    if (raw.isEmpty) return;
    int a = pos.clamp(0, raw.length - 1), b = a;
    bool boundary(String c) => '。！？，；\n'.contains(c);
    while (a > 0 && !boundary(raw[a - 1]) && pos - a < 80) {
      a--;
    }
    while (b < raw.length && b - pos < 100) {
      if (boundary(raw[b++])) break;
    }
    final path = book!.path;
    final note = desk
        .all(kinds[4], path)
        .where((e) => e['pos'] == a)
        .firstOrNull;
    final input = TextEditingController(text: note?['text'] as String?);
    await showDialog<void>(
      context: navigator.currentContext!,
      builder: (ctx) => AlertDialog(
        title: const Text('原句批注'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(converted.substring(a, b)),
              const SizedBox(height: 14),
              TextField(
                controller: input,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: '写下心得…',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              toggle(3, a, b);
              Navigator.pop(ctx);
            },
            child: Text(exists(3, a) ? '取消划线' : '划线'),
          ),
          FilledButton(
            onPressed: () {
              if (input.text.trim().isEmpty) return;
              setState(
                () => desk.put(
                  kinds[4],
                  path,
                  a,
                  end: b,
                  text: input.text.trim(),
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('保存笔记'),
          ),
        ],
      ),
    );
  }

  List<(int, int)> marks(int k) => [
    for (final item in desk.all(kinds[k], book!.path))
      (item['pos'] as int, item['endpos'] as int),
  ];
  Widget reader() {
    final b = book!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: '返回',
              onPressed: () => route(from),
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Text(
                lib.convert(b.title, script),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Song',
                  fontSize: 21,
                  color: ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              tooltip: '排版设置',
              onPressed: settings,
              icon: const Icon(Icons.text_fields),
            ),
            IconButton(
              tooltip: '导出',
              onPressed: () => route(3),
              icon: const Icon(Icons.file_download_outlined),
            ),
          ],
        ),
        if (b.cite.isNotEmpty)
          Text(
            b.cite,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: red, fontSize: 13),
          ),
        if (matches.isNotEmpty)
          Row(
            children: [
              small('命中 ${hitIndex + 1} / ${matches.length}'),
              const Spacer(),
              IconButton(
                tooltip: '上个结果',
                onPressed: () => jump(-1),
                icon: const Icon(Icons.arrow_upward),
              ),
              IconButton(
                tooltip: '下个结果',
                onPressed: () => jump(1),
                icon: const Icon(Icons.arrow_downward),
              ),
              IconButton(
                tooltip: '清除高亮',
                onPressed: () => setState(() => matches = []),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        const Divider(height: 12),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final dx = vertical ? size * leading : size + space,
                  dy = vertical ? size + space : size * leading;
              final grid = PageGrid(
                math.max(1, (c.maxWidth / dx).floor()),
                math.max(1, (c.maxHeight / dy).floor()),
                vertical,
              );
              final key = '${grid.columns}:${grid.rows}:$vertical';
              final reflow = gridKey != key;
              if (reflow) {
                gridKey = key;
                pages = grid.offsets(raw);
              }
              final page = pageFor(pages, anchor);
              if (reflow || page != current) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() {});
                });
              }
              current = page;
              final start = pages[current],
                  end = current + 1 < pages.length
                      ? pages[current + 1]
                      : raw.length;
              final direction = vertical ? -1 : 1;
              double drag = 0;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (e) {
                  final x = e.localPosition.dx / c.maxWidth;
                  if (x < .3) {
                    turn(current - direction);
                  } else if (x > .7) {
                    turn(current + direction);
                  } else {
                    settings();
                  }
                },
                onHorizontalDragStart: (_) => drag = 0,
                onHorizontalDragUpdate: (e) => drag += e.delta.dx,
                onHorizontalDragEnd: (e) {
                  if (drag.abs() > 32)
                    turn(current - drag.sign.toInt() * direction);
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 480),
                  layoutBuilder: (active, previous) => Stack(
                    fit: StackFit.expand,
                    children: [?active, ...previous],
                  ),
                  transitionBuilder: (child, anim) => Turn(
                    animation: anim,
                    right: forward == vertical,
                    color: paper,
                    child: child,
                  ),
                  child: Paper(
                    key: ValueKey((b.id, start, key)),
                    grid: grid,
                    body: converted.substring(start, end),
                    offset: start,
                    dx: dx,
                    dy: dy,
                    size: size,
                    ink: ink,
                    paper: paper,
                    choose: annotate,
                    matches: matches
                        .where((m) => m.$2 > start && m.$1 < end)
                        .toList(),
                    lines: marks(3),
                    notes: marks(4),
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 10),
        LayoutBuilder(
          builder: (ctx, box) {
            final d = vertical ? -1 : 1;
            return Row(
              children: [
                IconButton(
                  tooltip: vertical ? '下一页' : '上一页',
                  onPressed: current - d < 0 || current - d >= pages.length
                      ? null
                      : () => turn(current - d),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Directionality(
                    textDirection: vertical
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Slider(
                      value: current.toDouble(),
                      max: math.max(1, pages.length - 1).toDouble(),
                      onChanged: pages.length > 1
                          ? (x) => turn(x.round())
                          : null,
                    ),
                  ),
                ),
                small('${current + 1} / ${pages.length}'),
                IconButton(
                  tooltip: vertical ? '上一页' : '下一页',
                  onPressed: current + d < 0 || current + d >= pages.length
                      ? null
                      : () => turn(current + d),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            );
          },
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              action(
                exists(1, 0) ? '已收藏' : '收藏',
                () => toggle(1, 0, 0),
                icon: Icons.star_outline,
              ),
              action(
                exists(2, pages[current]) ? '已加签' : '书签',
                () => toggle(
                  2,
                  pages[current],
                  math.min(raw.length, pages[current] + 48),
                ),
                icon: Icons.bookmark_border,
              ),
              action('批注', () => annotate(anchor), icon: Icons.edit_outlined),
              action(night ? '日间' : '夜间', () {
                setState(() => night = !night);
                prefs();
              }, icon: Icons.contrast),
              small('长按原句可划线或记笔记'),
            ],
          ),
        ),
      ],
    );
  }

  Widget cabinet() {
    final items = desk.all(kinds[kind]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title('我的书斋'),
        const SizedBox(height: 10),
        choices(kinds, kind, (i) => setState(() => kind = i)),
        const Divider(),
        if (items.isEmpty) small('暂无${kinds[kind]}记录。可在阅读时添加。'),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) {
              final r = items[i], path = r['path'] as String;
              final b = lib.books.where((b) => b.path == path).firstOrNull;
              return ListTile(
                title: Text(b?.title ?? path),
                subtitle: small(
                  [
                    path,
                    r['text'] as String,
                  ].where((s) => s.isNotEmpty).join('\n'),
                ),
                onTap: b == null
                    ? null
                    : () => openBook(b, at: kind < 2 ? null : r['pos'] as int),
                trailing: IconButton(
                  tooltip: '移除此记录',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: navigator.currentContext!,
                      builder: (c) => AlertDialog(
                        title: Text('移除这条${kinds[kind]}？'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: const Text('取消'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('移除'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true && mounted)
                      setState(
                        () => desk.remove(kinds[kind], path, r['pos'] as int),
                      );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  int get outMode => pdfScript == 0 ? script : pdfScript - 1;
  bool get outVertical => layout == 0 ? vertical : layout == 2;
  Future<void> export() async {
    final b = book!;
    final original = txt;
    final name = original
        ? b.path.split('/').last
        : lib.convert(b.title, outMode) + '.pdf';
    setState(() => exporting = true);
    try {
      Uint8List bytes;
      if (original) {
        bytes = lib.blob(b.id, 'raw');
      } else {
        final font = rootBundle.load('assets/serif.ttf');
        final args = (
          text: lib.convert(raw, outMode),
          title: lib.convert(b.title, outMode),
          cite: b.cite,
          vertical: outVertical,
          size: layout == 0 ? size * .72 : 15.0,
          leading: layout == 0 ? leading : 1.8,
          spacing: layout == 0 ? space * .72 : 1.0,
          font: await font,
        );
        bytes = await compute(composePdf, args);
      }
      final dest = await saveDocument(name, bytes);
      if (dest != null) notify('已保存 $dest');
    } catch (e) {
      notify('导出失败 $e');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Widget output() {
    final b = book!;
    return ListView(
      children: [
        Row(
          children: [
            action('返回阅读', () => route(2), icon: Icons.arrow_back),
            const Spacer(),
            title('导出', font: 20),
          ],
        ),
        choices(
          ['PDF 排版', '原文 TXT'],
          txt ? 1 : 0,
          (i) => setState(() => txt = i == 1),
        ),
        if (!txt) ...[
          const SizedBox(height: 6),
          choices(
            ['跟随阅读', '现代横排', '传统竖排'],
            layout,
            (i) => setState(() => layout = i),
          ),
          choices(
            ['随阅读字形', '简体', '繁体'],
            pdfScript,
            (i) => setState(() => pdfScript = i),
          ),
          choices(
            ['封面', '正文'],
            cover ? 0 : 1,
            (i) => setState(() => cover = i == 0),
          ),
        ],
        const SizedBox(height: 12),
        if (txt) ...[
          small('保留源文件的原始编码、字形和标点。'),
          SelectableText(raw.substring(0, math.min(400, raw.length))),
        ] else
          Center(
            child: Container(
              width: 390,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: ivory,
                border: Border.all(color: jade, width: 1.4),
              ),
              child: Column(
                children: [
                  Text(
                    lib.convert(b.title, outMode),
                    style: const TextStyle(
                      fontSize: 21,
                      color: jade,
                      fontFamily: 'Song',
                    ),
                  ),
                  const Divider(),
                  if (cover)
                    const SizedBox(
                      height: 180,
                      child: Center(
                        child: Text(
                          '道 藏 书 阁',
                          style: TextStyle(
                            fontFamily: 'Song',
                            fontSize: 24,
                            color: seal,
                          ),
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 310,
                      child: LayoutBuilder(
                        builder: (ctx, c) {
                          final dx = outVertical ? 25.0 : 15.0,
                              dy = outVertical ? 15.0 : 25.0;
                          return Paper(
                            grid: PageGrid(
                              (c.maxWidth / dx).floor(),
                              (c.maxHeight / dy).floor(),
                              outVertical,
                            ),
                            body: lib.convert(
                              raw.substring(0, math.min(raw.length, 360)),
                              outMode,
                            ),
                            offset: 0,
                            dx: dx,
                            dy: dy,
                            size: 14,
                            ink: jade,
                            paper: ivory,
                          );
                        },
                      ),
                    ),
                  if (b.cite.isNotEmpty)
                    Text(
                      b.cite,
                      style: const TextStyle(color: jade, fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        small(txt ? b.path : '版式示意 · 导出完整经文，不含个人批注'),
        const SizedBox(height: 10),
        if (exporting)
          const LinearProgressIndicator()
        else
          FilledButton.icon(
            onPressed: export,
            icon: const Icon(Icons.download),
            label: Text(txt ? '保存原始 TXT' : '生成并保存 PDF'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = night ? Brightness.dark : Brightness.light;
    final theme = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: jade,
        brightness: dark,
        surface: paper,
      ),
      scaffoldBackgroundColor: paper,
      fontFamily: 'Song',
      useMaterial3: true,
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '道藏书阁',
      navigatorKey: navigator,
      scaffoldMessengerKey: messenger,
      theme: theme,
      home: Builder(
        builder: (ctx) {
          final wide = MediaQuery.sizeOf(ctx).width >= 770;
          final screen = switch (tab) {
            0 => shelves(),
            1 => find(),
            2 => reader(),
            3 => output(),
            _ => cabinet(),
          };
          return CallbackShortcuts(
            bindings: tab == 2
                ? {
                    const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                        turn(current + (vertical ? 1 : -1)),
                    const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                        turn(current + (vertical ? -1 : 1)),
                    const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                        turn(current + 1),
                    const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                        turn(current - 1),
                  }
                : <ShortcutActivator, VoidCallback>{},
            child: Focus(
              autofocus: true,
              child: PopScope(
                canPop: tab == 0 && folder.isEmpty,
                onPopInvokedWithResult: (done, result) {
                  if (done) return;
                  if (tab == 0) {
                    setState(() {
                      folder = filter = '';
                      bookFilter.clear();
                    });
                  } else {
                    route(
                      tab == 3
                          ? 2
                          : tab == 2
                          ? from
                          : 0,
                    );
                  }
                },
                child: Scaffold(
                  resizeToAvoidBottomInset: tab != 2,
                  appBar: AppBar(
                    toolbarHeight: wide ? 68 : 50,
                    backgroundColor: jade,
                    foregroundColor: ivory,
                    titleSpacing: wide ? 26 : 14,
                    title: Row(
                      children: [
                        Container(
                          color: seal,
                          padding: const EdgeInsets.all(4),
                          child: const Text(
                            '道',
                            style: TextStyle(fontSize: 18),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          '道藏书阁',
                          style: TextStyle(letterSpacing: 4, fontSize: 21),
                        ),
                      ],
                    ),
                    actions: [
                      if (wide)
                        for (int i = 0; i < 5; i++)
                          TextButton(
                            onPressed: () => route(i),
                            style: TextButton.styleFrom(
                              foregroundColor: i == tab
                                  ? const Color(0xffffd5a3)
                                  : ivory,
                              backgroundColor: i == tab ? Colors.white12 : null,
                            ),
                            child: Text(
                              labels[i],
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                      IconButton(
                        tooltip: night ? '日间' : '夜间',
                        onPressed: () {
                          setState(() => night = !night);
                          prefs();
                        },
                        icon: Icon(
                          night
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                  ),
                  bottomNavigationBar: wide
                      ? null
                      : NavigationBar(
                          height: 60,
                          selectedIndex: tab,
                          onDestinationSelected: route,
                          destinations: [
                            for (int i = 0; i < 5; i++)
                              NavigationDestination(
                                icon: Icon(icons[i]),
                                label: labels[i],
                              ),
                          ],
                        ),
                  body: SafeArea(
                    child: Row(
                      children: [
                        if (wide && tab == 0 && folder.isNotEmpty)
                          SizedBox(
                            width: 254,
                            child: ListView(
                              padding: const EdgeInsets.symmetric(
                                vertical: 16,
                                horizontal: 10,
                              ),
                              children: [
                                ListTile(
                                  title: title('原藏目录', font: 18),
                                  onTap: () => setState(() => folder = ''),
                                ),
                                for (final x in folders)
                                  ListTile(
                                    selected: x == folder,
                                    selectedTileColor: ink.withValues(
                                      alpha: .08,
                                    ),
                                    title: Text(
                                      x,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                    onTap: () => setState(() {
                                      folder = x;
                                      filter = '';
                                      bookFilter.clear();
                                    }),
                                  ),
                              ],
                            ),
                          ),
                        if (wide && tab == 0 && folder.isNotEmpty)
                          const VerticalDivider(width: 1),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1030),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: wide ? 32 : 13,
                                  vertical: wide ? 18 : 5,
                                ),
                                child: screen,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
