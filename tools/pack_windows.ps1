$ErrorActionPreference='Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$root=(Resolve-Path dist/Daozang).Path
$pack="$PWD\dist\Daozang-Windows-x64.zip"
python -c "import sys,zipfile,pathlib; root=pathlib.Path(sys.argv[1]); z=zipfile.ZipFile(sys.argv[2],'w',zipfile.ZIP_DEFLATED,compresslevel=1); [z.write(p,p.relative_to(root)) for p in root.rglob('*') if p.is_file()];z.close()" $root $pack
if($LASTEXITCODE){throw 'zip failed'}
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /codepage:65001 /target:winexe /platform:x64 "/out:$PWD\dist\Daozang-Setup.exe" "/resource:$pack,bundle.zip" "/win32icon:$PWD\app\windows\runner\resources\app_icon.ico" /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll "$PWD\tools\Setup.cs"
if($LASTEXITCODE){throw 'installer build failed'}
