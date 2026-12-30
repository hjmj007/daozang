"""Build an immutable offline library. Never write into data/source."""
import sys, re, sqlite3, zlib, json, csv, hashlib, unicodedata
from collections import defaultdict, Counter
from pathlib import Path
base=Path(__file__).resolve().parents[1]
source=base/'data/source'
assets=base/'app/assets'
reports=base/'reports'
sys.path.insert(0,str(base/'buildkit/py'))
import opencc
def table(name):
    result={}
    for row in (Path(opencc.__file__).parent/'dictionary'/name).read_text('utf8').splitlines():
        if not row or row.startswith('#'):continue
        k,v=row.split('\t')
        v=v.split()[0]
        if len(k)==len(v)==1 and max(ord(k),ord(v))<=65535:result[k]=v
    return result
simp=table('TSCharacters.txt')
trad=table('STCharacters.txt')
fold={**simp,**dict(zip('爲眞羣衆峯敎祕旣祗', '为真群众峰教秘既祗'))}
for c in list(fold):fold[c]=fold.get(fold[c],fold[c])
skip=''.join(chr(i) for i in range(65536) if chr(i).isspace() or unicodedata.category(chr(i))[0] in 'PZ')
mapping=str.maketrans({**fold,**dict.fromkeys(skip)})
def norm(t):return t.translate(mapping).lower()
def key(t):return re.sub(r'[\s《》]','',t.translate(str.maketrans(simp)))
def decode(raw):
    if raw.startswith((b'\xff\xfe',b'\xfe\xff')):return raw.decode('utf-16'),'utf-16'
    for codec in (['utf-8-sig'] if raw.startswith(b'\xef\xbb\xbf') else ['utf-8','gb18030']):
        try:return raw.decode(codec),codec
        except UnicodeDecodeError:pass
    raise ValueError('unreadable file')
def compile_all():
    assets.mkdir(exist_ok=True);reports.mkdir(exist_ok=True)
    dest=base/'data/staging.sqlite'
    if dest.exists():dest.unlink()
    db=sqlite3.connect(dest)
    db.executescript('''
    pragma journal_mode=off; pragma synchronous=off;
    create table books(id integer primary key,path text unique,title text,head text,cite text,digest text);
    create table body(id integer primary key,raw blob,original blob,normalized blob);
    create table postings(term text primary key,docs blob) without rowid;
    create table config(value text);
    ''')
    db.execute('insert into config values (?)',(json.dumps([simp,trad,fold,skip],ensure_ascii=False),))
    catalog=decode((base/'data/catalog.txt').read_bytes())[0].splitlines()
    volumes=[re.sub(r'\s+',' · ',line.strip()) for line in catalog if re.match('^第.+册\\s',line)]
    assert len(volumes)==49
    refs=defaultdict(list)
    for line in catalog:
        m=re.fullmatch(r'(\d\d)-(\d{3})-?(.+)',line.strip())
        if m:
            name=re.sub(r'^\d{4}-','',m[3])
            name=re.sub(r'[\(（][^()（）]*[\)）]$','',name)
            refs[key(name)].append('《中华道藏》'+volumes[int(m[1])-1]+' · '+line.strip())
    files=sorted(source.rglob('*.txt'))
    assert len(files)==1682
    def gettitle(p):
        parts=p.stem.split('-')
        return parts[1] if len(parts)>1 and parts[0].startswith(('正统道藏','续道藏')) else parts[0]
    names=Counter(key(gettitle(p)) for p in files)
    index=defaultdict(int); stats=Counter()
    with (reports/'经文清单.csv').open('w',encoding='utf-8-sig',newline='') as stream:
        out=csv.writer(stream);out.writerow(['相对路径','字节数','编码','SHA256','文件题名','首行','关联状态','目录原文','私用区与缺字符数'])
        for i,p in enumerate(files):
            raw=p.read_bytes();t,enc=decode(raw);t=t.replace('\r\n','\n').replace('\r','\n')
            title=gettitle(p);head=t.strip().split('\n')[0].strip()[:120];k=key(title)
            status='无精确匹配'
            if k in refs:
                if len(refs[k])!=1 or names[k]!=1:status='对应不唯一'
                elif key(head)!=k:status='卷首未确认'
                else:status='唯一匹配'
            cite=refs[k][0] if status=='唯一匹配' else ''
            path=p.relative_to(source).as_posix();digest=hashlib.sha256(raw).hexdigest()
            out.writerow([path,len(raw),enc,digest,title,head,status,cite,len(re.findall('[\ue000-\uf8ff□]',t))])
            stats[status]+=1;stats[enc]+=1
            db.execute('insert into books values (?,?,?,?,?,?)',(i,path,title,head,cite,digest))
            text=norm(t)
            db.execute('insert into body values (?,?,?,?)',(i,zlib.compress(raw),zlib.compress(t.encode()),zlib.compress(text.encode())))
            bit=1<<i
            for c in set(text):index[c]|=bit
            for pair in set(zip(text,text[1:])):index[''.join(pair)]|=bit
            if i%200==0: print(i,path,len(index),flush=True)
    def rows():
        for term,mask in index.items():
            bits=mask.to_bytes((mask.bit_length()+7)//8,'little')
            if mask.bit_count()*2<len(bits):
                ids=bytearray(b'L')
                while mask:
                    b=mask&-mask;ids.extend((b.bit_length()-1).to_bytes(2,'little'));mask-=b
                yield term,bytes(ids)
            else:yield term,b'B'+bits
    db.executemany('insert into postings values (?,?)',rows())
    db.commit()
    assert db.execute('pragma integrity_check').fetchone()[0]=='ok'
    assert db.execute("select count(*) from books where cite like '%15-001-冲虚至德真经'").fetchone()[0]==1
    db.close()
    dest.replace(assets/'library.sqlite')
    stats['索引项']=len(index);stats['源文件']=len(files);stats['目录编号行']=sum(map(len,refs.values()))
    (reports/'建库统计.json').write_text(json.dumps(stats,ensure_ascii=False,indent=2),'utf8')
    print(stats)
if __name__=='__main__':compile_all()
