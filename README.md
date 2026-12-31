# ARK-E Mobile

![Version](https://img.shields.io/badge/version-3.0.0-blue)
![License](https://img.shields.io/badge/license-MIT-green)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569b)
![Platform](https://img.shields.io/badge/platform-Android-3ddc84)
![Offline](https://img.shields.io/badge/works-offline-brightgreen)
![RTL](https://img.shields.io/badge/rtl-ready-8b5cf6)

ARK-E Mobile is the Android client of the ARK-E personal memory archive, built with Flutter. It keeps photos, stories, moods, locations, and threaded replies on the device, and its ZIP archive format is compatible with the web and desktop clients.

The ARK-E family:

- [arke](https://github.com/mh3nj/ArkE): browser web app (React + Vite).
- [arke-desktop](https://github.com/mh3nj/ArkE-desktop): Windows desktop client (C++20, Win32, GDI+).
- [arke-mobile](https://github.com/mh3nj/ArkE-mobile): this Android app (Flutter).

All three clients share the same archive format, so a ZIP exported from one can be imported into another.

## Screenshots

| Landing | Constellation |
|---------|---------------|
| ![Landing](docs/screenshots/mobile-landing.png) | ![Constellation](docs/screenshots/mobile-constellation.png) |

| Memory view | Add memory |
|-------------|------------|
| ![Memory view](docs/screenshots/mobile-memory-view.png) | ![Add memory](docs/screenshots/mobile-add-memory.png) |

| Gift card | Theme Studio |
|-----------|--------------|
| ![Gift card](docs/screenshots/mobile-gift.png) | ![Theme Studio](docs/screenshots/mobile-theme-studio.png) |

| About |
|-------|
| ![About](docs/screenshots/mobile-about.png) |

Screenshots were captured from the release APK on the Android 16 emulator (Pixel 6, 1080 x 2400).

## Features

- **Landing scene**: animated black hole landing screen with memory nodes.
- **Constellation**: memories as a constellation canvas, with mood filter and text search.
- **Memory view**: photo, story, mood badge, location, view count, and threaded replies up to three levels deep.
- **Add and edit memories**: pick a photo, compress it on device, write a story, choose a mood, and add a location.
- **Moods**: five default moods plus custom moods with your own label, emoji, and color.
- **Gift card**: export a memory as a styled PNG card and share it through the Android share sheet.
- **Theme Studio**: 34 light and dark themes from `mh3nj-themes`, plus custom themes.
- **Archive export and import**: export a ZIP with `memories.json` and `images/`, and import an archive from the web or desktop client.
- **Nine languages**: English, Persian, German, Arabic, Turkish, Japanese, Korean, Chinese, and Hindi, with RTL layout for Persian and Arabic.
- **No accounts, no tracking, no telemetry.**

## Data privacy

| Aspect | Implementation |
|--------|----------------|
| Memories, replies, moods, themes | Hive boxes on the device |
| Photos | compressed files in the app documents `media/` folder |
| Tracking, analytics, telemetry | none |
| Network requests | only for a generic link you paste (title and preview fetch through `api.allorigins.win`) |

All other features work fully offline.

## Tech stack

| Area | Choice |
|------|--------|
| Framework | Flutter 3.x, Dart 3.5+ |
| State | `flutter_riverpod` (plain providers, no codegen) |
| Local storage | `hive` and `hive_flutter`, hand-written JSON models |
| Photos | `image_picker`, `flutter_image_compress` |
| Archives | `archive`, `file_picker`, `share_plus` |
| i18n | `easy_localization`, `intl` |
| Other | `path_provider`, `url_launcher`, `http`, `uuid` |

Architecture notes are in [ARCHITECTURE.md](ARCHITECTURE.md).

## Build an APK

Requirements:

- Flutter 3.x with the Android toolchain configured (`flutter doctor`)
- Android SDK and JDK 17 or newer
- On Windows, set `JAVA_HOME` to Android Studio's JBR if the default Java is old

```bash
flutter pub get
flutter build apk --release
```

The APK is written to:

```
build/app/outputs/flutter-apk/app-release.apk
```

To build per ABI (smaller APKs):

```bash
flutter build apk --release --split-per-abi
```

The default release configuration signs with debug keys so the APK can be installed for testing. To publish on Google Play, create a keystore, add `android/key.properties`, and configure `signingConfigs` in `android/app/build.gradle.kts`. Never commit a keystore or `key.properties`.

### Build notes for restricted networks

If `storage.googleapis.com`, `dl.google.com`, or `pub.dev` are slow or blocked on your network, set the official Flutter China mirrors before building:

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
```

Also check that `android/local.properties` contains your own SDK paths:

```properties
sdk.dir=C:\\Users\\<you>\\AppData\\Local\\Android\\Sdk
flutter.sdk=C:\\flutter
```

`android/local.properties` is machine-specific and is not committed.

Version 3.0.0 uses AGP 9.0.1 and Gradle 9.1.0. Two plugin build fixes may be needed in the local pub cache after a clean `pub get` on a restricted network:

- `android_file_picker-2.4.1/android/build.gradle.kts`: add `maven.aliyun.com` mirrors before `google()` in its buildscript repositories.
- `flutter_image_compress_common-1.1.1/android/build.gradle`: raise `compileSdkVersion 34` to `36`.

## Tests and checks

```bash
flutter analyze
flutter test
```

The test suite covers theme presets, theme JSON round trips, theme merging, and color parsing.

## Project structure

```
.
├── android/                 Android project (applicationId com.arke.ark_e)
├── assets/
│   ├── images/              Logo and adaptive icon
│   ├── textures/            Star field texture
│   └── translations/        JSON translations for 9 languages
├── lib/
│   ├── data/                ArkE repository, media store, mood and theme repositories
│   ├── models/              Memory, reply, mood, theme, location, link preview
│   ├── providers/           Riverpod providers
│   ├── screens/             Landing, constellation, memory view, gift, modals
│   ├── theme/               Colors, text styles, 34 mh3nj presets
│   ├── utils/               Link detection and preview fetching
│   ├── widgets/             Replies, composer, menu drawer, link cards, life review scene
│   └── main.dart
├── docs/screenshots/        Screenshot files used in this README
├── test/                    Unit and widget tests
├── ARCHITECTURE.md          Design notes and decisions
└── LICENSE
```

## Reporting issues

Found a bug or an issue? Email [report@mh3n.com](mailto:report@mh3n.com) or open an issue on the [GitHub repository](https://github.com/mh3nj/ArkE-mobile/issues). You can use the bug report template, or simply describe the problem in your own words.

## Credits

- Developed by [Mohsen Jafari](https://mh3n.com) at [Dahgan](https://dahgan.com), with brand identity by [Parsegan](https://parsegan.com).
- Developer: [Mohsen Jafari](https://mh3n.com) ([github.com/mh3nj](https://github.com/mh3nj))

## License

MIT. See [LICENSE](LICENSE).
