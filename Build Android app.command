#!/bin/bash
# Builds the Android app and installs it if a phone is plugged in.
cd "$(dirname "$0")"; mkdir -p build; exec > >(tee build/android.log) 2>&1
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
STUDIO="/Applications/Android Studio.app/Contents/jbr/Contents/Home"; [ -d "$STUDIO" ] && export JAVA_HOME="$STUDIO"
if [ ! -d "$ANDROID_HOME" ]; then echo "NEEDS ANDROID STUDIO. Install it from https://developer.android.com/studio, open it once"; echo "and let it finish its setup, then run this again."; exit 1; fi
echo "Building the Android app. The first build downloads its tools, so allow a few minutes."
echo "sdk.dir=$ANDROID_HOME" > android/local.properties
if (cd android && ./gradlew --console=plain assembleRelease); then
  cp android/app/build/outputs/apk/release/app-release.apk "SDW Visuals.apk"; echo
  if "$ANDROID_HOME/platform-tools/adb" get-state >/dev/null 2>&1; then "$ANDROID_HOME/platform-tools/adb" install -r "SDW Visuals.apk" && echo "DONE. Installed on the phone."
  else echo "DONE. SDW Visuals.apk is in this folder. Plug in a phone with USB debugging on and run this again, or send the file to the phone and open it."; fi
else echo; echo "FAILED. Tell Claude the Android build failed; the details are saved in build/android.log."; fi
