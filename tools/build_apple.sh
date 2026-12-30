#!/usr/bin/env bash
# Local builds only. No automatic uploads, external signing or publication.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "$(uname -s)" != Darwin ]; then echo 'macOS and Xcode required' >&2; exit 1; fi
mkdir -p dist reports
cd app
flutter --version
xcodebuild -version
flutter pub get
flutter test test/reader_test.dart
case "${1:-both}" in
  macos|both)
    flutter build macos --release
    artifact="$(find build/macos/Build/Products/Release -maxdepth 1 -name '*.app' -print -quit)"
    test -d "$artifact"
    test -s "$artifact/Contents/Frameworks/App.framework/Resources/flutter_assets/assets/library.sqlite"
    hdiutil create -volname "道藏书阁" -srcfolder "$artifact" -format UDZO "../dist/Daozang-macOS-$(date +%Y%m%d%H%M%S).dmg"
    ;;
esac
case "${1:-both}" in
  ios|both)
    flutter build ios --release --no-codesign
    test -s build/ios/iphoneos/Runner.app/Frameworks/App.framework/flutter_assets/assets/library.sqlite
    echo 'Unsigned iOS build only. Select the team in Xcode before archiving.'
    ;;
  ipa) flutter build ipa --release ;;
esac
