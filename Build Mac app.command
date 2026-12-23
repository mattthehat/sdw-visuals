#!/bin/bash
# Builds the Mac app, puts it in this folder and opens it.
cd "$(dirname "$0")"; mkdir -p build; exec > >(tee build/mac.log) 2>&1
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
echo "Building the Mac app. The first build takes a minute or two."; xcodebuild -version
if xcodebuild -project apple/SDWVisuals.xcodeproj -scheme "SDW Visuals" -configuration Release -destination "generic/platform=macOS" -derivedDataPath build/apple ONLY_ACTIVE_ARCH=NO -quiet build; then
  osascript -e 'quit app "SDW Visuals"' >/dev/null 2>&1
  /usr/bin/ditto "build/apple/Build/Products/Release/SDW Visuals.app" "SDW Visuals.app" && open "SDW Visuals.app"
  echo; echo "DONE. SDW Visuals is open. Drag it to Applications to keep it."
else echo; echo "FAILED. Tell Claude the Mac build failed; the details are saved in build/mac.log."; fi
