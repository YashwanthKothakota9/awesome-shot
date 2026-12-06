#!/bin/bash
# Builds Awesome Shot.app (Release) and packages it into dist/AwesomeShot.dmg.
set -euo pipefail
cd "$(dirname "$0")/.."

xcodegen generate
xcodebuild -project AwesomeShot.xcodeproj -scheme AwesomeShot -configuration Release \
  -derivedDataPath build clean build | tail -3

APP="build/Build/Products/Release/Awesome Shot.app"
mkdir -p dist
rm -f dist/AwesomeShot.dmg
create-dmg \
  --volname "Awesome Shot" \
  --window-size 540 360 \
  --icon-size 120 \
  --icon "Awesome Shot.app" 140 170 \
  --app-drop-link 400 170 \
  --hide-extension "Awesome Shot.app" \
  dist/AwesomeShot.dmg "$APP"
echo "DMG ready: dist/AwesomeShot.dmg"
