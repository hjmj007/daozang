from pathlib import Path
import hashlib, shutil, zipfile, plistlib
base = Path(__file__).resolve().parents[1]
src, out = base/'app', base/'ios-cloud'
out.mkdir(exist_ok=True)
for name in ['lib','ios','assets']:
    for f in (src/name).rglob('*'):
        if not f.is_file() or f.name == 'library.sqlite': continue
        if f.suffix not in {'.dart','.plist','.swift','.h','.xcconfig','.png','.json','.storyboard','.pbxproj','.xcschememanagement','.xcworkspacedata','.xcscheme','.xcsettings','.txt','.ttf'}: continue
        if any(p in ('ephemeral','Pods','xcuserdata','.symlinks') for p in f.parts) or f.name.startswith(('Generated','flutter_export')): continue
        dest=out/f.relative_to(src)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(f,dest)
for f in ['pubspec.yaml','pubspec.lock','.gitignore','ios/.gitignore']:
    shutil.copyfile(src/f,out/f)
assert plistlib.loads((out/'ios/Runner/Info.plist').read_bytes())['CFBundleDisplayName']=='道藏书阁'
parts=out/'volumes'
parts.mkdir(exist_ok=True)
for p in parts.glob('library.part[0-9][0-9][0-9]'):
    p.unlink()
db=src/'assets/library.sqlite'
def digest(p):
    with p.open('rb') as stream: return hashlib.file_digest(stream,'sha256').hexdigest()
h=hashlib.sha256()
with db.open('rb') as stream:
    i=0
    while data:=stream.read(20*1024*1024):
        p=parts/f'library.part{i:03d}'
        p.write_bytes(data)
        h.update(p.read_bytes())
        i+=1
assert h.hexdigest()==digest(db)
(out/'checksums.txt').write_text(''.join(digest(f)+'  assets/'+f.name+'\n' for f in [db,src/'assets/serif.ttf']),encoding='ascii',newline='\n')
archive=base/'dist/Daozang-iOS-Cloud-Source.zip'
with zipfile.ZipFile(archive,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=2) as z:
    for f in out.rglob('*'):
        if f.is_file() and '.git' not in f.parts: z.write(f,f.relative_to(out).as_posix())
with zipfile.ZipFile(archive) as z:
    assert z.testzip() is None and '.github/workflows/ios.yml' in z.namelist()
    print(len(z.namelist()),'files;',i,'volumes;',archive.stat().st_size,'bytes')
