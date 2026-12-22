# FuelTrack

Offline-first fuel sales recording application for Android.

## Implemented

- Material 3 four-section navigation.
- Versioned SQLite database with Petrol and Diesel defaults.
- Duplicate-safe fuel category management.
- Integer storage for litres and money.
- Manual sale entry and transaction history.
- Camera capture and Google ML Kit text recognition.
- Flexible number extraction and OCR confidence checks.
- Private application photo storage.
- Seven-day startup, resume and WorkManager cleanup.
- Photo-unavailable state that preserves transaction records.
- Daily dashboard totals and fuel category breakdown.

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

The app requires Android SDK 23 or newer and the `CAMERA` permission. No internet connection is required for core recording, OCR or reporting.
