"""从干净检出或本地工程打包公开源码和离线库。"""
import hashlib
import subprocess
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
dist = root / 'dist'
dist.mkdir(exist_ok=True)
paths = ['app','tools','manual','reports','docs','data','ios-cloud/.github',
         'LICENSE','NOTICE.md','README.md','使用指南.md','BUILD.md','.gitignore','.gitattributes']
sources = subprocess.check_output(['git','ls-files','-z','--',*paths], cwd=root)
names = set(sources.decode().strip('\0').split('\0'))
if len([n for n in names if n.startswith('data/source/')]) != 1682:
    raise RuntimeError('请在完整 Git 仓库中运行，并核对本版经文清单。')
names.add('app/assets/library.sqlite')
with zipfile.ZipFile(dist/'Daozang-Source.zip','w',zipfile.ZIP_DEFLATED,compresslevel=2) as z:
    for name in sorted(names):
        f = root / name
        if f.is_symlink() or f.suffix.lower() in {'.p8','.pem','.p12','.key','.keystore','.jks','.mobileprovision'} or f.name in {'key.properties','local.properties','desk.sqlite','.env'}:
            raise ValueError(name)
        z.write(f,name)
with zipfile.ZipFile(dist/'Daozang-Source.zip') as z:
    assert z.testzip() is None
with (dist/'SHA256SUMS.txt').open('w',encoding='utf8',newline='\n') as out:
    for p in sorted(dist.iterdir()):
        if p.suffix in {'.exe','.zip','.apk','.aab','.ipa','.pdf','.docx'}:
            with p.open('rb') as stream:
                print(hashlib.file_digest(stream,'sha256').hexdigest(),p.name,sep='  ',file=out)
