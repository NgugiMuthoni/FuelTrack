# FuelTrack

Offline-first fuel sales recording application for Android.

## Implemented

- Material 3 four-section navigation.
- Versioned SQLite database with Petrol and Diesel defaults.
- Duplicate-safe fuel category management.
- Integer storage for litres and money.
- Manual sale entry and transaction history.
- Guided dispenser camera capture with a two-row layout guide and retake option.
- Position-based OCR maps the upper display row to cash amount and the lower row to litres.
- Automatic display crop detection, optional manual crop adjustment, and local image preprocessing.
- Full-screen OCR fallback, confidence checks, and editable values with explicit confirmation before saving.
- Local recognition-correction logging stores numeric feedback only; photographs are never logged or transmitted.
- Private application photo storage.
- Seven-day startup, resume and WorkManager cleanup.
- Photo-unavailable state that preserves transaction records.
- Daily dashboard totals and fuel category breakdown.

## Requirements

### Development and Build

- Flutter 3.47 or newer with Dart 3.13 or newer. The project is currently tested with Flutter 3.50.3 and Dart 3.14.3.
- Android SDK and platform tools configured for Flutter development.
- JDK 17 for Android builds.
- Internet access is needed to download Flutter packages during setup with `flutter pub get`.

### Android Device

- Android 6.0 (API 23) or newer.
- Camera permission and a working camera are required for dispenser scanning. Manual sale entry and reporting remain available without a camera.
- Local storage for the SQLite database and private dispenser photos.
- No internet connection is required for normal sale recording, on-device OCR, or reporting after installation.

## Run

```powershell
cd C:\Users\Steve\FuelTrack
flutter pub get
flutter test
flutter run
```

## Build debug APK

```powershell
flutter build apk --debug
```

The APK is written to `build/app/outputs/flutter-apk/app-debug.apk`.

Core sale recording, OCR, and reporting work offline after installation.


