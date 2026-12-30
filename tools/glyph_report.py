"""Identify legacy custom-font slots without guessing the intended glyph."""
import sqlite3,csv,zlib,re
from pathlib import Path
from collections import Counter
base=Path(__file__).resolve().parents[1]
db=sqlite3.connect((base/'app/assets/library.sqlite').as_uri()+'?mode=ro',uri=True)
characters=Counter()
n=0
with (base/'reports/私用字排查.csv').open('w',newline='',encoding='utf-8-sig') as out:
    writer=csv.writer(out)
    writer.writerow(['原文件','私用字符总次数','不同码位数','字码及次数','首处上下文'])
    for path,body in db.execute('select path, original from books join body using(id) order by id'):
        t=zlib.decompress(body).decode('utf8')
        counts=Counter(re.findall('[\ue000-\uf8ff]',t))
        if not counts: continue
        pos=t.index(next(iter(counts)))
        n+=1
        characters.update(counts)
        writer.writerow([path,sum(counts.values()),len(counts),' '.join('U+%04X×%s'%(ord(c),k) for c,k in counts.most_common()),t[max(0,pos-14):pos+15].replace('\n',' ')])
print(n,len(characters),sum(characters.values()))
