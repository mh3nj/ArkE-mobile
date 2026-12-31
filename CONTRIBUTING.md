# Contributing to ARK-E Mobile

Thanks for your interest in ARK-E Mobile. Issues and pull requests are welcome.

## Before you start

- Open an issue first for large changes, new features, or refactors.
- Keep pull requests focused on one change.
- Do not commit `build/`, `.dart_tool/`, `android/local.properties`, keystores, or `key.properties`.

## Development setup

Requirements:

- Flutter 3.x and Dart 3.5 or newer
- Android SDK and an emulator or device
- JDK 17 or newer

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Code style

- Follow `analysis_options.yaml` and the `flutter_lints` rules.
- Keep models hand-written. Do not add `build_runner` codegen without discussing it in an issue first.
- Use Riverpod providers in `lib/providers/` rather than passing state through widget constructors.
- Use `Directionality`-aware widgets and `BorderDirectional`/`EdgeInsetsDirectional` for RTL support. Check Persian and Arabic when you change layout code.
- Every user-facing string must exist in all nine files in `assets/translations/`.
- Keep the archive format compatible with the web app: `memories.json` with base64 images and an `images/` folder.
- Do not add analytics or tracking dependencies.

## Pull request checklist

- [ ] `flutter analyze` reports no errors or warnings.
- [ ] `flutter test` passes.
- [ ] `flutter build apk --release` succeeds.
- [ ] RTL screens (Persian, Arabic) and the memory view flow were checked on a device or emulator.
- [ ] New strings are added to every translation file.

## Commit messages

Use short imperative messages, for example:

```
Fix RTL padding in reply card
Add custom theme import validation
```

## License

By contributing, you agree that your work is licensed under the MIT License.
