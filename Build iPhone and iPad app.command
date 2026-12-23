#!/bin/bash
# Checks the iPhone and iPad app compiles, then opens Xcode so it can be signed with your Apple ID and installed.
cd "$(dirname "$0")"; mkdir -p build; exec > >(tee build/iphone.log) 2>&1
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
echo "Checking the iPhone and iPad app. This takes a minute or two."; xcodebuild -version
if xcodebuild -project apple/SDWVisuals.xcodeproj -scheme "SDW Visuals" -configuration Release -destination "generic/platform=iOS" -derivedDataPath build/iphone CODE_SIGNING_ALLOWED=NO -quiet build; then
  open apple/SDWVisuals.xcodeproj
  echo; echo "DONE. In Xcode: plug in the phone, choose it at the top of the window,"
  echo "set your Team under Signing & Capabilities (first time only), then press Run."
else echo; echo "FAILED. Tell Claude the iPhone build failed; the details are saved in build/iphone.log."; fi
