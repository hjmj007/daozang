$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot '..')
$env:FLUTTER_ROOT="$PWD\buildkit\flutter"
$env:PUB_CACHE="$PWD\buildkit\pub"
$env:Path="$env:FLUTTER_ROOT\bin;$env:Path"
$env:FLUTTER_SUPPRESS_ANALYTICS="true"
$out="$PWD\dist\Daozang"
New-Item -ItemType Directory -Force "$out\data" | Out-Null
# The lightweight Windows host uses native Win32 dialogs and system SQLite.
# Stage only the pure Dart dependencies. No Apple or Android native build hooks.
$stage="$PWD\buildkit\winapp"
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item -Recurse -Force app/lib,app/assets $stage
Get-Content app/pubspec.yaml | Where-Object {$_ -notmatch '^  (sqlite3_flutter_libs|file_selector|path_provider):'} | Set-Content "$stage/pubspec.yaml" -Encoding utf8
$s=Get-Content "$stage/lib/storage.dart" -Raw -Encoding utf8
$s=$s.Replace("import 'package:path_provider/path_provider.dart';","import 'windows_only.dart';").Replace("import 'package:file_selector/file_selector.dart';","")
Set-Content "$stage/lib/storage.dart" $s -Encoding utf8
@'
import 'dart:io';
Future<Directory> getApplicationSupportDirectory() async => throw UnsupportedError('non-Windows');
Future<Directory> getApplicationDocumentsDirectory() async => throw UnsupportedError('non-Windows');
Future<Directory> getTemporaryDirectory() async => Directory.systemTemp;
Future<File?> getSaveLocation({String? suggestedName}) async => throw UnsupportedError('non-Windows');
'@ | Set-Content "$stage/lib/windows_only.dart" -Encoding utf8
Push-Location $stage
flutter --no-version-check pub get --offline
if($LASTEXITCODE){throw 'Dependency resolution failed'}
flutter --no-version-check assemble --output=build/standalone -dTargetPlatform=windows-x64 -dBuildMode=release '-dTargetFile=lib/main.dart' -dTrackWidgetCreation=false -dTreeShakeIcons=false release_bundle_windows-x64_assets
if($LASTEXITCODE){throw 'AOT build failed'}
Copy-Item -Force 'build/standalone/windows/app.so' "$out\data"
Copy-Item -Recurse -Force 'build/standalone/flutter_assets' "$out\data"
Pop-Location
$eng="$env:FLUTTER_ROOT\bin\cache\artifacts\engine"
Copy-Item -Force "$eng\windows-x64-release\flutter_windows.dll","$eng\windows-x64-release\license.windows_flutter.md" "$out"
Copy-Item -Force "$eng\windows-x64\icudtl.dat" "$out\data"
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /codepage:65001 /target:winexe /platform:x64 "/out:$out\Daozang.exe" "/win32icon:$PWD\app\windows\runner\resources\app_icon.ico" /r:System.Windows.Forms.dll /r:System.Drawing.dll "$PWD\tools\Window.cs"
if($LASTEXITCODE){throw 'Windows host build failed'}
