# Bass · 8D — Bass boost & 3D/8D/16D audio converter (Flutter, Android + iOS)

A single Flutter codebase that lets the user:
1. Pick an offline song from device storage (MP3 and other audio formats).
2. Turn on **bass boost** (adjustable dB).
3. Choose a **surround mode**: 3D, 8D or 16D.
4. **Apply & play** a preview, and **Export** the processed MP3 to keep/share.

The effects are real FFmpeg audio filters, so they work identically on Android
and iOS for both preview and export.

---

## How the effects work
| Control      | FFmpeg filter                              | What it does                         |
|--------------|--------------------------------------------|--------------------------------------|
| Bass boost   | `bass=g=<dB>:f=110:w=0.5`                  | Low-shelf boost around 110 Hz        |
| 3D           | `extrastereo=m=1.8` + `aecho`              | Wider stereo image + room reflection |
| 8D           | `apulsator=hz=0.08` + `aecho`              | Slow left↔right sweep + space        |
| 16D          | `apulsator=hz=0.15` + `aecho`              | Faster, more intense sweep           |

"8D/16D" are not official audio standards — they are auto-panning + reverb.
This is exactly what popular "8D converter" apps do under the hood.

> **Real-time note:** effects are applied by processing the file (a few seconds
> per song), then played — not true real-time DSP. Results are identical; true
> real-time would require native audio code per platform.

---

## Project setup (do this once)

You need Flutter installed: https://docs.flutter.dev/get-started/install

```bash
# 1. Create a fresh Flutter project (gives you the android/ios scaffolding)
flutter create bass8d
cd bass8d

# 2. Replace/add these files from this package:
#    - pubspec.yaml
#    - lib/main.dart
#    - lib/home_page.dart
#    - lib/audio_engine.dart
#    Merge the permissions from android/app/src/main/AndroidManifest.xml
#    into the manifest Flutter generated.

# 3. Get dependencies
flutter pub get
```

### Android config (android/app/build.gradle)
FFmpeg needs a modern min SDK. Set:
```gradle
android {
    compileSdk 34
    defaultConfig {
        minSdk 24          // FFmpeg requires 24+
        targetSdk 34
    }
}
```

### iOS config (ios/Podfile)
Set the platform near the top:
```ruby
platform :ios, '14.0'
```
Add to `ios/Runner/Info.plist` so the file picker can read the music library:
```xml
<key>NSAppleMusicUsageDescription</key>
<string>Needed to load songs you choose.</string>
```
Then:
```bash
cd ios && pod install && cd ..
```

---

## Run it
```bash
flutter run            # on a connected phone or emulator
```

---

## Build the Android APK

```bash
# Smaller, per-architecture APKs (recommended — FFmpeg makes builds large)
flutter build apk --release --split-per-abi
```
Output files land in:
```
build/app/outputs/flutter-apk/app-arm64-v8a-release.apk   <-- most modern phones
build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk
build/app/outputs/flutter-apk/app-x86_64-release.apk
```
Copy the `arm64-v8a` APK to your phone and install it (enable "Install unknown
apps" for your file manager). For a single universal APK instead, drop
`--split-per-abi`.

### Play Store build (AAB)
```bash
flutter build appbundle --release
```

## Build for iOS
An Apple Developer account + a Mac with Xcode are required. Open
`ios/Runner.xcworkspace` in Xcode, set your signing team, then:
```bash
flutter build ipa --release
```

---

## Licensing heads-up
The FFmpeg "full-gpl" build includes GPL components. If you publish the app,
review FFmpeg/GPL licensing for your situation. For a smaller, LGPL-friendlier
binary you can switch the dependency to an audio-only / min variant of the
package and confirm it still includes `libmp3lame`, `apulsator`, `aecho`,
`bass`, and `extrastereo`.

## Where exported files go
Saved to the app's documents folder under `Bass8D/`. To also make them appear
in the phone's public Music/Downloads folder, add a MediaStore (Android) /
Photos-Files (iOS) save step — a good next enhancement.
