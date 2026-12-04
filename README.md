# ScanPro

ScanPro is an offline-first document scanner and PDF reader for Android 8.0+ and iOS 14+. Phase 1 contains the complete single-page capture flow: live camera preview, native page detection, manual crop confirmation, non-destructive enhancement, PDF/Image/Both export, and an app-private library.

## Status

Phase 1 implementation. The PDF reader, OCR, batch scanning, vault, cloud sync, and advanced dewarp are deliberately scheduled for later phases; the UI does not pretend those features are complete.

## Toolchain

- Flutter stable with Dart 3.3+
- Android Studio / Android SDK 34+ and JDK 17
- Xcode 15+ and CocoaPods for iOS
- Python 3.10+ with `opencv-python` only for the optional crop benchmark

## Run

```bash
flutter pub get
flutter gen-l10n
flutter run
```

For iOS:

```bash
cd ios && pod install && cd ..
flutter run -d ios
```

The checked-in Android host is intentionally minimal. If a fresh checkout reports that `android/gradle/wrapper/gradle-wrapper.jar` is missing, create the host once with the trusted Flutter SDK and copy the generated wrapper JAR from the Flutter template; do not download an executable wrapper from an untrusted URL.

## Verify

```bash
flutter analyze
flutter test
flutter test test/features/scan/domain
python scripts/benchmark_crop.py --self-test
```

## Architecture

The project uses feature-first Clean Architecture. Domain code has no Flutter dependency; platform channels implement document detection; Riverpod owns application state; repositories isolate persistence.

See [`docs/architecture.md`](docs/architecture.md) for boundaries and data flow.

## Privacy

Captures remain in application-private storage. The current implementation sends no analytics and makes no network requests. Sharing occurs only after an explicit user action.

## Phase 1 limitations

- Batch capture supports up to the memory available to the current process; very large scans are not yet tiled.
- OCR text layer, searchable PDF, and full filter presets are later-phase features.
- The Drift/SQLite metadata index does not yet expose folders, tags, OCR text, or recycle-bin retention.
- Camera flash, grid, focus, gallery import, and batch controls are visible shell controls and are not yet fully wired.
- The benchmark harness is included, but the required 500-image hardware benchmark has not been run in this environment.

## Dependency licenses

Runtime and development dependency licenses are listed in [`docs/dependencies.md`](docs/dependencies.md).
