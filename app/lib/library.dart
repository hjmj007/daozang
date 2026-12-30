import 'dart:convert';
import 'dart:io';
import 'dart:ffi';
import 'dart:typed_data';
import 'package:sqlite3/sqlite3.dart';
import 'package:sqlite3/open.dart';

typedef Book = ({
  int id,
  String path,
  String title,
  String cite,
  String digest,
});
typedef Hit = ({int id, int count, int offset, String snippet, String counts});
void prepareSqlite() {
  if (Platform.isWindows)
    open.overrideFor(
      OperatingSystem.windows,
      () => DynamicLibrary.open('winsqlite3.dll'),
    );
}

class Library {
  final Database db;
  late final List<Book> books;
  late final Map<int, int> simp, trad, fold;
  late final Set<int> skip;
  Library(String path) : db = sqlite3.open(path, mode: OpenMode.readOnly) {
    final cfg =
        jsonDecode(
              db.select('select value from config').first['value'] as String,
            )
            as List;
    Map<int, int> mapping(int n) => {
      for (final e in (cfg[n] as Map).entries)
        (e.key as String).codeUnitAt(0): (e.value as String).codeUnitAt(0),
    };
    simp = mapping(0);
    trad = mapping(1);
    fold = mapping(2);
    skip = (cfg[3] as String).codeUnits.toSet();
    books = [
      for (final r in db.select('select * from books order by id'))
        (
          id: r['id'] as int,
          path: r['path'] as String,
          title: r['title'] as String,
          cite: r['cite'] as String,
          digest: r['digest'] as String,
        ),
    ];
  }
  Uint8List blob(int id, String field) => Uint8List.fromList(
    zlib.decode(
      db.select('select $field from body where id=?', [id]).first[field]
          as Uint8List,
    ),
  );
  String original(int id) => utf8.decode(blob(id, 'original'));
  String convert(String text, int mode) {
    if (mode == 2) return text;
    final map = mode == 0 ? simp : trad;
    return String.fromCharCodes(text.codeUnits.map((c) => map[c] ?? c));
  }

  String norm(String text) => String.fromCharCodes(
    text.codeUnits.where((c) => !skip.contains(c)).map((c) => fold[c] ?? c),
  ).toLowerCase();
  List<String> terms(String q) => q
      .split(RegExp(r'\s+'))
      .map(norm)
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();
  Set<int> docs(String term) {
    final rows = db.select('select docs from postings where term=?', [term]);
    if (rows.isEmpty) return {};
    final bytes = rows.first['docs'] as Uint8List;
    if (bytes[0] == 76)
      return {
        for (int i = 1; i < bytes.length; i += 2) bytes[i] + bytes[i + 1] * 256,
      };
    return {
      for (int i = 1; i < bytes.length; i++)
        for (int j = 0; j < 8; j++)
          if (bytes[i] & (1 << j) != 0) (i - 1) * 8 + j,
    };
  }

  List<(int, int)> positions(
    String raw,
    List<String> words, {
    int limit = 1000000,
  }) {
    if (words.isEmpty) return [];
    final t = norm(raw), offsets = Uint32List(raw.length);
    int j = 0;
    for (int i = 0; i < raw.length; i++) {
      if (!skip.contains(raw.codeUnitAt(i))) offsets[j++] = i;
    }
    final result = <(int, int)>[];
    for (final word in words) {
      int start = 0;
      while (result.length < limit) {
        int pos = t.indexOf(word, start);
        if (pos < 0) break;
        result.add((offsets[pos], offsets[pos + word.length - 1] + 1));
        start = pos + word.length;
      }
    }
    result.sort((a, b) => a.$1.compareTo(b.$1));
    return result;
  }

  List<Hit> query(String q, String folder, bool titleOnly) {
    final words = terms(q);
    if (words.isEmpty) return [];
    Set<int> ids = {
      for (final b in books)
        if (b.path.startsWith(folder)) b.id,
    };
    if (!titleOnly) {
      for (final word in words) {
        final chars = word.runes.toList();
        if (chars.length == 1) {
          ids = ids.intersection(docs(word));
          continue;
        }
        for (int i = 1; i < chars.length; i++) {
          ids = ids.intersection(
            docs(String.fromCharCodes([chars[i - 1], chars[i]])),
          );
          if (ids.isEmpty) return [];
        }
      }
    }
    final results = <Hit>[];
    for (final id in ids) {
      final t = titleOnly
          ? norm(books[id].title)
          : utf8.decode(blob(id, 'normalized'));
      if (!words.every(t.contains)) continue;
      int count = 0;
      final counts = <String>[];
      for (final w in words) {
        final n = w.allMatches(t).length;
        count += n;
        if (words.length > 1) counts.add('$w $n 处');
      }
      final pos = t.indexOf(words.first);
      final snippet = t.substring(
        (pos - 14).clamp(0, t.length),
        (pos + words.first.length + 30).clamp(0, t.length),
      );
      results.add((
        id: id,
        count: count,
        offset: pos,
        snippet: snippet,
        counts: counts.join(' · '),
      ));
    }
    results.sort((a, b) => b.count.compareTo(a.count));
    return results;
  }

  void close() => db.dispose();
}

List<Hit> searchLibrary((String, String, String, bool) args) {
  prepareSqlite();
  final lib = Library(args.$1);
  try {
    return lib.query(args.$2, args.$3, args.$4);
  } finally {
    lib.close();
  }
}

class Desk {
  final Database db;
  Desk(String path) : db = sqlite3.open(path) {
    db.execute('pragma busy_timeout=5000');
    db.execute(
      'create table if not exists records (kind text, path text, pos integer, endpos integer, text text, stamp integer, primary key(kind,path,pos))',
    );
    db.execute(
      'create table if not exists settings (k text primary key,v text)',
    );
  }
  List<Row> all(String kind, [String? path]) => db.select(
    'select * from records where kind=? ' +
        (path == null ? '' : 'and path=? ') +
        'order by stamp desc',
    [kind, ?path],
  );
  void put(
    String kind,
    String path,
    int pos, {
    int end = 0,
    String text = '',
  }) => db.execute('insert or replace into records values(?,?,?,?,?,?)', [
    kind,
    path,
    pos,
    end,
    text,
    DateTime.now().microsecondsSinceEpoch,
  ]);
  void remove(String kind, String path, int pos) => db.execute(
    'delete from records where kind=? and path=? and pos=?',
    [kind, path, pos],
  );
  void save(String key, String value) =>
      db.execute('insert or replace into settings values(?,?)', [key, value]);
  String? read(String key) =>
      db.select('select v from settings where k=?', [key]).firstOrNull?['v']
          as String?;
}
