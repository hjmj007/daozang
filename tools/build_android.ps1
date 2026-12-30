$ErrorActionPreference='Stop'
Set-Location (Join-Path $PSScriptRoot '..')
New-Item -ItemType Directory -Force dist|Out-Null
if(Test-Path buildkit/jdk21.0.13_1){
 $env:JAVA_HOME="$PWD\buildkit\jdk21.0.13_1"
 $env:ANDROID_HOME="$PWD\buildkit\android"
 $env:GRADLE_USER_HOME="$PWD\buildkit\gradle"
 $env:FLUTTER_ROOT="$PWD\buildkit\flutter"
 $env:PUB_CACHE="$PWD\buildkit\pub"
 $env:Path="$env:FLUTTER_ROOT\bin;$env:JAVA_HOME\bin;$env:Path"
}
Push-Location app
flutter pub get
if(!(Test-Path '.dart_tool/package_config.json')){throw 'Run flutter pub get to resolve dependencies'}
if(Test-Path '../buildkit/gradle-9.5.0/bin/gradle.bat'){
 $sdk=$env:ANDROID_HOME.Replace('\','/')
 $flutter=$env:FLUTTER_ROOT.Replace('\','/')
 "flutter.sdk=$flutter","sdk.dir=$sdk","flutter.buildMode=release","flutter.versionName=0.1.0","flutter.versionCode=1" | Set-Content android/local.properties -Encoding ascii
 Push-Location android
 & ..\..\buildkit\gradle-9.5.0\bin\gradle.bat --no-daemon --max-workers=4 :app:assembleRelease :app:bundleRelease '-Ptarget-platform=android-arm64,android-arm,android-x64' '-Ptree-shake-icons=false'
 if($LASTEXITCODE){throw 'Gradle build failed'}
 Pop-Location
}else{
 flutter build apk --release --no-tree-shake-icons
 if($LASTEXITCODE){throw 'APK build failed'}
 flutter build appbundle --release --no-tree-shake-icons
 if($LASTEXITCODE){throw 'AAB build failed'}
}
Copy-Item build/app/outputs/apk/release/app-release.apk ../dist/Daozang-Android-test.apk
Copy-Item build/app/outputs/bundle/release/app-release.aab ../dist/Daozang-Android-test.aab
Pop-Location
