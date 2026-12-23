# VERTEX Sports Field Booking

VERTEX is a Flutter app for booking football pitches and padel courts in Egypt. Customer, Field Owner and Administrator workflows use Firebase Authentication and Cloud Firestore in `vertex-82993` on the Spark plan.

## Run the app

```powershell
flutter pub get
flutter run -d edge
```

For Android, run `flutter devices`, then `flutter run -d <device-id>` using a connected device or emulator. Public registration offers Customer and Field Owner accounts. Use your verified email to sign in. For the three approved QA accounts on the provisioned Windows profile, open `.local/firebase-test-accounts.clixml` privately with `Import-Clixml`. Each entry contains a Windows-encrypted `PSCredential`. Account identifiers and the matched records appear in the [hosted test evidence](verification/firebase-hosted-smoke.json).

## Verify and build

```powershell
dart format lib test
flutter analyze
flutter test
npm ci
npm test
flutter build web
flutter build apk --debug
```

`npm test` uses the Auth and Firestore emulators in the isolated `demo-vertex-mobile` project. With emulators running, `flutter run --debug -d edge --dart-define=VERTEX_EMULATOR=true` connects Flutter to the same local services. For an Android emulator, add `--dart-define=VERTEX_EMULATOR_HOST=10.0.2.2`. Standard Flutter runs connect to the hosted project. [Full run and USB installation instructions](RUN_INSTRUCTIONS.md)

To preview the compiled web build on Windows, run `python -m http.server 8790 --bind 127.0.0.1 --directory build/web` and open the [local preview](http://127.0.0.1:8790).

Reservations use Cairo local time and prices in EGP. Optional venue deposits are arranged outside VERTEX. The app supports persistent Light and Dark Mode across all roles, real-time booking and moderation notifications, immutable `moderationEvents` audit records, and six deployed composite Firestore indexes on `vertex-82993`.

## Project guide

- [Backend implementation and verification](BACKEND_REPORT.md)
- [Final verification report](FINAL_VERIFICATION_REPORT.md)
- [Firestore schema and indexes](FIREBASE_SCHEMA.md)
- [SRS requirement mapping](SRS_COVERAGE.md)
- [Mobile Applications lecture mapping](COURSE_COVERAGE.md)
- [Frontend implementation history](FRONTEND_REPORT.md)
