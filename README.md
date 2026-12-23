# SDW Visuals

Plays the band's looping videos on a projector or TV, and switches between them live. One interface, three apps: iPhone and iPad, Android, and a native Mac app.

## Get the code

```sh
git clone https://github.com/mattthehat/sdw-visuals.git
cd sdw-visuals
```

Clone it rather than downloading the ZIP, so the build files stay runnable. The videos are kept separately: see [Loops](#loops).

The interface is already built (`shared/www/app.js`), so you only need Node.js if you change something in `ui/`.

## Build for each device

| Device | Runs on | You need | Double-click |
|---|---|---|---|
| [Mac](#mac) | macOS 13 or later | Xcode | `Build Mac app.command` |
| [iPhone and iPad](#iphone-and-ipad) | iOS or iPadOS 16 or later | A Mac with Xcode, an Apple Account | `Build iPhone and iPad app.command` |
| [Android](#android-phones-and-tablets) | Android 8 or later | Android Studio | `Build Android app.command` |

Each build file saves its log in `build/`. Built so far: Mac, with Xcode 27.3.

### Mac

1. Install Xcode from the App Store and open it once, so it can finish setting itself up.
2. Double-click `Build Mac app.command`. It makes `SDW Visuals.app` in this folder and opens it.
3. Drag the app to Applications to keep it.

From Terminal:

```sh
xcodebuild -project apple/SDWVisuals.xcodeproj -scheme "SDW Visuals" \
  -configuration Release -destination "generic/platform=macOS" \
  -derivedDataPath build/apple build
```

The app ends up in `build/apple/Build/Products/Release`. It's signed for use on the Mac that built it. Giving it to someone else without a security warning needs a paid Apple Developer account.

### iPhone and iPad

1. Double-click `Build iPhone and iPad app.command`. It checks that the app compiles, then opens the project in Xcode.
   If it says the iOS platform is missing, install it in Xcode under **Settings > Components**.
2. In Xcode, add your Apple Account under **Settings > Accounts**.
3. Select the **SDW Visuals** target, open **Signing & Capabilities** and choose your **Team**. You only do this once.
   If Xcode says the bundle identifier is taken, change `net.slowdownworld.visuals` to something of your own.
4. Connect the device by cable, unlock it and tap **Trust**.
5. Turn on **Settings > Privacy & Security > Developer Mode** on the device, and let it restart.
6. Choose the device at the top of the Xcode window and press **Run**.
7. If the device won't open the app, allow your account under **Settings > General > VPN & Device Management**.

**Before a gig:** with a free Apple Account the app stops opening 7 days after it was signed, and you have to install it again from Xcode. With a paid Apple Developer account it lasts about a year.

### Android phones and tablets

1. Install [Android Studio](https://developer.android.com/studio), open it once and let its setup finish. That includes the Java it needs.
2. In **Settings > Languages & Frameworks > Android SDK**, tick **Android 16 (API 36)** and apply.
3. On the phone, open **Settings > About phone** and tap **Build number** seven times. Then turn on **USB debugging** in **Developer options**. Names vary a little between makes.
4. Connect the phone by cable and accept the debugging prompt.
5. Double-click `Build Android app.command`. It builds `SDW Visuals.apk` in this folder and installs it.

No cable? Build it anyway, send `SDW Visuals.apk` to the phone and open it there. Android will ask you to allow installs from that app.

From Terminal, on a Mac, Windows or Linux computer:

```sh
cd android
./gradlew assembleRelease        # gradlew.bat on Windows
```

The file ends up in `android/app/build/outputs/apk/release`. If Gradle can't find the Android SDK, set `ANDROID_HOME` to its folder.

The app is signed with the building computer's own debug key. To install an update built on a different computer, delete the app from the phone first, which also deletes any loops added on it.

### Connecting a projector or TV

| Device | How |
|---|---|
| Mac | HDMI or a USB-C adapter, set as an extended display rather than mirrored |
| iPhone or iPad with USB-C | USB-C to HDMI adapter |
| iPhone or iPad with Lightning | Lightning Digital AV Adapter |
| Android | USB-C to HDMI adapter, only if the phone supports video output. Many don't, so test it |

Any of them can also use wireless display (AirPlay or Cast), but a cable is safer on stage.

## Use

- **Tap a loop** to fade to it. **Black** blanks the screen without losing your place.
- **Projector:** phones and tablets send the picture to it as soon as it's connected. On the Mac, click **Show on** at the top left.
- **No projector output?** Show the loop full screen on the phone and mirror the phone. Swipe to change loop, double-tap to leave.
- **Edit set:** reorder, rename, change speed, take loops out of the set, or add your own MP4 or MOV files.
- **Keyboard or Bluetooth page-turn pedal:** arrows or Page Up/Down step through the set, 1 to 9 jump, B blanks the screen.

## Loops

The videos aren't in this repository. A fresh copy builds and runs without them, but only shows loops whose files are present. To put them back, keep the finished videos in a `loops` folder next to this one and run `tools/update-loops.sh` (needs ffmpeg). It copies them into `shared/loops` and makes the small previews.

To add a loop that ships with the app, add a line to `shared/loops/loops.json` and to that script.

## Files

| Path | Purpose |
|---|---|
| `shared/www`, `shared/loops` | The interface and the loops, used by every app |
| `ui/` | Interface source (TypeScript). `npm install`, then `npm run build` to rebuild it, or `npm run try` and open `/www/index.html` at the address it prints to try it in a browser |
| `apple/` | Xcode project: Swift, one target for iPhone, iPad and Mac |
| `android/` | Gradle project: Java, Media3 for playback |
| `tools/update-loops.sh` | Brings new renders from `../loops` into the app |
