from pathlib import Path
import hashlib, sqlite3, zipfile, json, zlib, collections
from fontTools.ttLib import TTFont
base=Path(__file__).resolve().parents[1]
dist=base/'dist'
def sha(f):
    h=hashlib.sha256()
    with f:
        for block in iter(lambda:f.read(1024*256),b''):h.update(block)
    return h.hexdigest()
dbfile=base/'app/assets/library.sqlite'
digest=sha(dbfile.open('rb'))
results={}
for name in ['Daozang-Windows-x64.zip','Daozang-Android-test.apk','Daozang-Android-test.aab']:
    with zipfile.ZipFile(dist/name) as f:
        assert not f.testzip()
        matches=[n for n in f.namelist() if n.endswith('assets/library.sqlite')]
        assert len(matches)==1
        actual=sha(f.open(matches[0]))
        assert digest==actual
        results[name]=actual
assert digest==sha((dist/'Daozang/data/flutter_assets/assets/library.sqlite').open('rb'))
con=sqlite3.connect(dbfile.as_uri()+'?mode=ro',uri=True)
cmap=TTFont(base/'app/assets/serif.ttf').getBestCmap()
missing=collections.Counter()
for (original,) in con.execute('select original from body'):
    text=zlib.decompress(original).decode()
    missing.update(c for c in set(text) if not c.isspace() and ord(c) not in cmap)
results['原文在内置宋体中未覆盖的不同字符数']=len(missing)
results['其中私用区字符']=sum(0xe000<=ord(c)<=0xf8ff for c in missing)
results['私用区及缺字示例']=['U+%04X'%ord(c) for c,count in missing.most_common(12)]
con.close()
(base/'reports/包内数据校验.json').write_text(json.dumps(results,ensure_ascii=False,indent=2),'utf8')
print(results)
