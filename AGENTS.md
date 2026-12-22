# FuelTrack Agent Guide

This file gives coding agents the current project state, implementation conventions, and safest next steps. Read this before changing the app.

## Project Summary

FuelTrack is an offline-first Android fuel sales recording app for Kenyan shilling (KES) transactions. It uses local SQLite storage, Google ML Kit text recognition for dispenser readings, private app photo storage, and WorkManager for photo cleanup.

- Project root: `C:\Users\Steve\FuelTrack`
- Primary platform: Android
- Framework: Flutter 3.50.3 stable
- Dart: 3.14.3
- Database: SQLite through `sqflite`
- State management: `provider`
- UI package: `material_ui` 1.14.0
- Currency: Kenyan Shilling (KES)

## Current Status

As of 2026-12-22:

- The application is implemented and has a debug APK available.
- A recent `flutter analyze` completed with no issues.
- `flutter test` completed with all 19 tests passing.
- A recent debug build completed successfully.
- APK: `build/app/outputs/flutter-apk/app-debug.apk`
- APK copy: `releases/FuelTrack-1.0.0+1-debug.apk`
- APK size from the latest build: 216,822,779 bytes (approximately 206.7 MiB).

The remaining major release-confidence work is real-device testing, especially camera/OCR accuracy on actual dispenser displays.

## Implemented Features

### Navigation and State

- Material 3 app shell with four sections:
  - Daily dashboard
  - Record sale
  - Photo archive
  - Settings
- `FuelTrackProvider` owns the in-memory fuel types and sales lists.
- App startup initializes the provider and performs photo cleanup.
- Photo cleanup runs on startup, resume, and through a periodic WorkManager task.

### Dashboard

- Select a date with a date picker.
- Refresh sales for the selected date.
- Show collected KES, litres sold, and transaction count.
- Group totals and counts by fuel category.
- Uses integer-backed sales values and formats them for display.

### Sale Entry and History

- Record a sale with:
  - Fuel category
  - Litres
  - Total amount in KES
  - Optional dispenser photograph
- Capture OCR values and prefill litres and amount.
- Save OCR-derived unit price metadata when available.
- Record payment method as M-Pesa, cash, or bank card.
- Edit litre, amount, and fuel category for recent transactions.
- Edit the payment method for recent transactions.
- Delete transactions with confirmation.
- Show up to 20 recent transactions on the recording screen.
- Validate positive litres and positive amounts before saving.

### Camera and OCR

- Uses the rear camera when available and requests automatic focus/exposure where supported.
- Shows a two-row scanning guide: TOP = cash amount; BOTTOM = litres.
- Captures and retains the original photograph; OCR works on a temporary processed copy.
- Uses Google ML Kit Latin text recognition locally on the device.
- Detects a likely display crop from the bounding boxes of numeric OCR lines, then expands the crop around both rows.
- Supports optional manual crop adjustment on the captured image; manual retries reuse the full-screen OCR result.
- Converts the crop to grayscale with a mild contrast increase and scales it up by 1.25x (capped at 2200 px per dimension).
- Assigns the upper numeric row to cash amount and the lower numeric row to litres using bounding-box vertical positions, not OCR return order.
- Falls back to full-screen label-aware and position-aware OCR when specialized extraction is incomplete or uncertain.
- Keeps application-level confidence components for display region, upper field, lower field, and numeric format; ML Kit output is not treated as a confidence score.
- Supports decimal and grouped numeric formats, including comma decimals and thousands separators.
- Retains the existing label-aware parser for displays that include labels such as litres, volume, total, amount, cash, price, unit, and rate.
- Checks amount against litres and an independently recognized unit price when available; missing unit price is not a rejection reason.
- Shows readings for review, keeps the sale form editable, and asks for explicit confirmation before saving OCR-prefilled values.
- Provides a retake action and glare guidance. OCR failures still allow manual entry and preserve the captured photo for archiving.
- Writes local-only recognition/correction metadata to `ocr_feedback.jsonl` in app documents storage. It records numeric values and confidence only; it does not store photos or photo paths and does not transmit data.

Recognition limitations that still need validation:

- Automatic region detection uses OCR text bounds; it is not a general-purpose computer-vision rectangle detector.
- The preprocessor currently performs crop, grayscale/contrast adjustment, and modest upscaling. It does not perform perspective rectification, deskew, adaptive thresholding, or denoising.
- Validate orientation handling and behavior under glare, low light, sunlight, blur, partial occlusion, and perspective distortion using real dispenser photos and Android devices before claiming field accuracy.
- There is no representative real-photo fixture set yet. Unit tests validate geometric field assignment, parsing, region bounds, and validation rules, not camera/ML Kit accuracy.

### Fuel Categories

- `Petrol` and `Diesel` are seeded on first database creation.
- Category names are case-insensitively unique.
- Names are trimmed and limited to 40 characters.
- A category with historical sales is deactivated instead of deleted.
- An unused category can be deleted.
- Category names display alphabetically.

### SQLite Data Model

Database location: app documents directory, `fueltrack.db`.

The database is versioned and currently at version 2.

`fuel_types`:

- `id INTEGER PRIMARY KEY AUTOINCREMENT`
- `name TEXT NOT NULL COLLATE NOCASE`
- `created_at TEXT NOT NULL`
- `is_active INTEGER NOT NULL DEFAULT 1`
- Unique `name`

`fuel_sales`:

- `id TEXT PRIMARY KEY`
- `fuel_type_id INTEGER NOT NULL`, foreign key to `fuel_types.id`
- `litres_milli INTEGER NOT NULL`, with a non-negative check
- `amount_cents INTEGER NOT NULL`, with a non-negative check
- `payment_method TEXT NOT NULL DEFAULT 'cash'`
- `unit_price INTEGER`, nullable
- `created_at TEXT NOT NULL`
- `photo_path TEXT`, nullable
- `photo_available INTEGER NOT NULL DEFAULT 1`
- `photo_captured_at TEXT`, nullable
- `photo_deleted_at TEXT`, nullable

Indexes exist on sale `created_at` and `fuel_type_id`.

Foreign keys are enabled with `PRAGMA foreign_keys = ON`.

Future migrations should be implemented in `_upgradeDatabase` in `lib/data/database/app_database.dart`.

The `app_settings` table stores the selected photo retention period. Version 2
adds this table and the sale payment method; older sale rows migrate as cash.

### Integer Storage Rules

Keep monetary and volume precision in integer units:

- Litres: milli-litres (`litresMilli`)
- Currency: cents (`amountCents`)
- Unit price: cents per litre (`unitPrice`) where applicable

Display conversions:

- Litres: `litresMilli / 1000`
- KES amount: `amountCents / 100`
- Unit price: `unitPrice / 100`

Do not replace integer storage with floating-point database values.

### Photos and Archive

- Captured photos are copied into the app documents directory under `photos/<year>/<month>/`.
- Filenames include capture time and original filename.
- The photo archive lists sales that have a photo path.
- InteractiveViewer opens available photos.
- Missing or expired photos are marked unavailable and retain the sales record.
- Photo retention is selectable as 1, 2, or 3 weeks, or 1 to 6 months (default: 1 week).
- Cleanup is attempted on startup, app resume, and daily through WorkManager.
- The archive can export an individual available image to the device's Pictures/FuelTrack folder.
- A date-range PDF sales report can be generated from the dashboard and saved to Downloads/FuelTrack.
- Core transactions remain usable if photo archiving or cleanup fails.

## Source Layout

- `lib/main.dart` - app bootstrap, WorkManager setup, theme, Provider registration
- `android/app/src/main/kotlin/com/fueltrack/fueltrack/MainActivity.kt` - Android MediaStore export implementation
- `lib/core/services/photo_storage.dart` - private photo archive and retention cleanup
- `lib/core/services/device_file_saver.dart` - Android device export channel for images and reports
- `lib/core/services/sales_report_pdf.dart` - date-range PDF report generation
- `lib/core/services/dispenser_image_preprocessor.dart` - temporary local crop, grayscale/contrast processing, and scaling
- `lib/core/services/ocr_feedback_log.dart` - private correction records without image data
- `lib/data/database/app_database.dart` - SQLite schema and migrations
- `lib/data/models/fuel_sale.dart` - sale model and database conversion
- `lib/data/models/payment_method.dart` - supported sale payment methods
- `lib/data/models/photo_retention_period.dart` - supported photo retention options
- `lib/data/models/fuel_type.dart` - fuel category model and database conversion
- `lib/data/repositories/fuel_repository.dart` - database CRUD operations
- `lib/domain/services/dispenser_ocr_parser.dart` - OCR number parsing and confidence logic
- `lib/domain/services/dispenser_display_detector.dart` - OCR-bounds-based display crop estimation
- `lib/domain/services/dispenser_reading_validator.dart` - field and optional unit-price consistency checks
- `lib/domain/services/dispenser_recognition_service.dart` - position-first OCR orchestration and full-screen fallback
- `lib/presentation/fueltrack_provider.dart` - app state and repository coordination
- `lib/presentation/app_shell.dart` - navigation and lifecycle cleanup
- `lib/presentation/dashboard/dashboard_screen.dart` - daily sales dashboard
- `lib/presentation/reports/sales_report_screen.dart` - date-range report selection and export
- `lib/presentation/record_sale/record_sale_screen.dart` - manual entry and OCR sale flow
- `lib/presentation/record_sale/capture_dispenser_screen.dart` - camera and ML Kit capture
- `lib/presentation/archive/photo_archive_screen.dart` - photo listing and preview
- `lib/presentation/settings/settings_screen.dart` - categories and app settings
- `test/` - widget and model/OCR tests

## Dependencies

Key dependencies in `pubspec.yaml`:

- `material_ui: ^1.14.0`
- `intl: ^0.20.3`
- `provider: ^6.1.2`
- `sqflite: ^2.3.3+1`
- `path_provider: ^2.1.4`
- `camera: ^0.11.0+2`
- `google_mlkit_text_recognition: ^0.15.0`
- `workmanager: ^0.7.0`
- `pdf: ^3.14.0`
- `uuid: ^4.5.0`

The Dart SDK constraint is `^3.13.0`. The app currently uses Flutter 3.50.3 stable and Dart 3.14.3.

All app and widget test imports have been migrated to `package:material_ui/material_ui.dart`. This package exports the Material UI compatibility surface used by the app.

## Android Build Configuration

- Application ID: `com.fueltrack.fueltrack`
- NDK version: `28.2.13676358`
- Java and Kotlin JVM target: Java 17
- Android Manifest permissions: `android.permission.CAMERA` and
  `android.permission.WRITE_EXTERNAL_STORAGE` (limited to API 28 and below for exports)
- Camera feature is optional (`android.hardware.camera.any`, not required)
- Debug release signing currently uses the Android debug key
- Gradle wrapper: 9.3.1
- Android Gradle Plugin: 9.1.1
- Kotlin settings: 2.2.21

The release build still needs a real release signing configuration and release-specific validation before publication.

## Known Toolchain Warnings

A build reports future compatibility warnings:

- Gradle 9.3.1 is near Flutter's minimum supported range and should eventually move to at least 9.5.0.
- AGP 9.1.1 should eventually move to at least 9.3.1.
- Kotlin should eventually move to at least 2.4.20.
- The app currently applies the Kotlin Gradle Plugin directly; future Flutter versions expect Built-in Kotlin migration.
- The `workmanager` plugin applies KGP and may need a compatible updated plugin or upstream migration before a future Flutter build-tool upgrade.

Do not update Gradle, AGP, Kotlin, or WorkManager as an isolated random bump. Check plugin compatibility and perform a fresh analyze/test/build after all toolchain changes.

## Testing

Current test files:

- `test/dispenser_ocr_parser_test.dart` - decimal litres, comma decimals, grouped currency, guessed values, and inconsistent display values
- `test/dispenser_recognition_test.dart` - crop estimation and optional mathematical validation
- `test/fuel_sale_test.dart` - integer conversion and optional photo metadata round trips
- `test/photo_retention_period_test.dart` - weekly and calendar-month expiration calculations
- `test/sales_report_pdf_test.dart` - PDF report generation
- `test/widget_test.dart` - basic Material app rendering

Run from the project root:

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

The debug APK output is:

```text
build/app/outputs/flutter-apk/app-debug.apk
```

## Material Migration

The app was migrated from the deprecated Flutter Material import style to `package:material_ui/material_ui.dart`.

The migration required:

- Raising the Dart SDK minimum to `^3.13.0`.
- Raising `intl` to `^0.20.3` because `material_ui` 1.14.0 requires a compatible `intl` range.
- Adding `material_ui: ^1.14.0` once at the top-level dependency section.
- Updating all app and test Material imports.

The dependencies may need to be refreshed after package updates:

```powershell
flutter pub get
flutter pub outdated
```

## OCR Implementation Notes

The parser in `lib/domain/services/dispenser_ocr_parser.dart` supports two paths:

- The specialized path sorts numeric lines by bounding-box vertical center and maps the upper row to cash and lower row to litres.
- The full-screen fallback first uses labels and then uses row position if the label/magnitude result is incomplete or uncertain.

For the labelled path, it extracts numeric tokens and prioritizes:

1. Find litres/volume labels and nearby numeric tokens.
2. Find total/amount/cash labels and nearby numeric tokens.
3. Find unit price/rate labels and nearby numeric tokens.
4. Guess litres and amount values only when labels cannot provide a result.
5. Mark inferred or unlabelled values as uncertain.
6. Cross-check litres, unit price, and total amount if all values are independently identified.

Numeric parsing behavior:

- Mixed comma/dot input uses the last separator as the decimal separator.
- Repeated separators are treated as thousands grouping where appropriate.
- Three-digit decimal parts can be interpreted as thousands for monetary values in context.
- Litres are converted from a double to milli-litres using rounding.
- Amounts are converted from a double to cents using rounding.
- Inferred unit price uses integer-compatible cents-per-litre scaling; confirmed user values are used to refresh inferred unit-price metadata before save.

Coding agents should keep parser changes covered by `test/dispenser_ocr_parser_test.dart`, especially:

- `0.72`, `12.345`, and other fractional litres
- Zero totals
- `1,234.50` and other grouped/decimal amounts
- Unlabelled values
- Label and nearby-line association
- Litres/unit-price/total disagreement
- Reversed OCR order for top-cash/bottom-litres readings
- Top/bottom positioning in full-screen fallback
- Unit-price scaling and crop detection

## Implementation Conventions

- Preserve integer storage for litres and currency.
- Keep database operations in `FuelRepository`, not directly in widgets.
- Keep app-wide state in `FuelTrackProvider`.
- Keep reusable OCR and photo behavior in domain/core services.
- Use UTC ISO 8601 strings for persisted timestamps.
- Use `DateTime.now()` for local UI capture timestamps and convert database timestamps to UTC where storage APIs require it.
- Use Provider and existing `material_ui` widgets rather than introducing a second state/UI system.
- Deactivate categories with sales history; only delete categories that have no sales.
- Mark missing photos unavailable instead of deleting the sale.
- Add focused tests for parser, model serialization, repository, or widget behavior when changing those areas.
- Run analyze and tests before and after Android dependency or build configuration changes.
- Update `README.md` for meaningful user-facing feature, workflow, setup, or requirement changes; update this guide when architecture, conventions, or agent-relevant project status changes.
- Commit and push completed changes to the configured GitHub remote unless the user explicitly asks not to; inspect remote state first and never force-push as a routine operation.

## Recommended Next Work

1. Test camera capture and OCR on a physical Android device with multiple dispenser models.
2. Add real-label and real-noise OCR fixtures or tests if common misreads are discovered.
3. Add repository/database integration tests for create, update, delete, category deactivation, and date filtering.
4. Verify photo cleanup and missing-photo behavior on a real device.
5. Upgrade Gradle, AGP, Kotlin, and WorkManager in a compatibility pass when plugin support is confirmed.
6. Configure a proper release keystore and signing setup.
7. Add release build and Play/side-load validation before distribution.

## Safe Completion Checklist

Before handing off a code change:

- [ ] The change follows existing Provider/repository/service boundaries.
- [ ] Litres and currency precision are not degraded to floats in storage.
- [ ] Database migrations are considered if schema changes are made.
- [ ] Missing, expired, or archived photos do not delete sale records.
- [ ] OCR-prefilled values remain reviewable and editable.
- [ ] Relevant README and agent-guide documentation is current.
- [ ] `flutter analyze` passes.
- [ ] `flutter test` passes.
- [ ] `flutter build apk --debug` succeeds when Android code or dependencies changed.
- [ ] Completed changes are committed and pushed unless the user requested otherwise.
