# VERTEX final test results

## December 23, 2026 final release run

Final verification executed after removing the Admin Dashboard SRS/suspension banner and deploying the verified Firestore ruleset (`108ea8a6-3236-4892-be09-fe75b9f6771e`) and composite index configuration to `vertex-82993`.

| Check | Result |
| --- | --- |
| `flutter analyze` | Passed — **0 issues** (3.9 s). |
| `flutter test` | Passed — **56 / 56** tests (covers Owner, Player, Auth/loading states, Dark Mode + theme interpolation + transparent logo, codec moderation parsing, and Admin Dashboard/Users/Fields/reason-required moderation flows). |
| `npm test` (Auth & Firestore emulators, `demo-vertex-mobile`) | Passed — **14 / 14** scenarios (OpenJDK 25 / Node 24), including immutable `moderationEvents`, `restrictionReason`/`restrictedAt`, banned self-read vs protected-feed denial, and FR20 cross-checks. |
| Production `firebaserules:test` (`vertex-82993`) | Passed — **7 / 7** checks verifying verified Admin list access on `users`, `facilities`, `fields`, and `moderationEvents`, plus denial of unauthenticated, unverified, Player list, and Admin update requests on `moderationEvents`. |
| `flutter build web --no-wasm-dry-run` | Passed — built `build/web` cleanly (26.1 s); served on loopback `http://127.0.0.1:52769` (HTTP 200). |
| `flutter build apk --debug` | Passed — built `build/app/outputs/flutter-apk/app-debug.apk` (34.8 s, 208,780,383 bytes, SHA-256 `B8B4BFE4ED2E82EDA3547D15BB3E92A5967DD2617793DCBCB553879BDF9E8DB0`). |
| Sensitive data & credentials audit | Clean — 0 secrets/tokens/keys/admin passwords/admin emails in repo text files (`Mobile/test/support/demo_data.dart` holds only the in-memory fixture `demoPassword`). |

**Notes:** On `vertex-82993`, existing root collections contain 3 `users` profiles (0 missing `name`), 1 `facilities` doc, 1 `fields` doc, and 0 `moderationEvents` docs. The new `moderationEvents` composite index (`recipientId ASC, createdAt DESC`) showed `CREATING` immediately after deploy; Admin's query (`orderBy('createdAt', desc)`) uses the single-field index immediately. Widget-test screenshots in `verification/` are rendered via the Flutter test harness (bundled Roboto & MaterialIcons); `admin-dashboard-*.png` captures predate the final banner removal. Interactive authenticated Admin sign-in using the private password and physical Android device testing remain manual checks.

## December 14, 2026 manual QA follow-up

The [manual QA report](MANUAL_QA_FIXES_REPORT.md#verification) records the current run. Added coverage includes canonical phone validation and profile privacy, malformed and corrected snapshots, strict authorization values, field image replacement, map coordinate ordering, loading versus empty availability, consecutive-slot confirmation, ledger contention, authoritative pricing, complete cancellation and failed reschedule rollback.

The results below are from the previous audit and apply to that build.

## Previous audit


Final audit run on December 14, 2026, Cairo time. Local integration tests used `demo-vertex-mobile`. Hosted checks used the approved QA accounts in `vertex-82993`.

## Automated checks

| Check | Result |
| --- | --- |
| `flutter clean` and `flutter pub get` | Passed. Dependencies resolved with Flutter 3.50.2. |
| `dart format lib test` and `flutter analyze` | Passed with zero analysis findings. |
| `flutter test` | 23 passed. All 21 existing tests passed and two new image-processing tests passed. |
| `npm test` | 10 Firebase emulator scenarios passed. A final sandboxed rerun also passed all 10 and shut down the emulators. The wrapper then returned 2 because the Firebase CLI could not write its update-check cache outside the workspace. |
| `npm audit` | Zero reported vulnerabilities in the Firebase test harness. |
| Flutter production web build | Passed. Served via a fresh Windows loopback origin for Edge visual review. |
| Flutter Android debug build | Passed. A read-only check of the final APK verified the v2 signature and protected content digest, package `com.vertex.vertex`, Internet permission, and ARM64, ARMv7 and x86-64 libraries. [APK verification data](verification/final/apk.json) |

The emulator scenarios independently verified Firebase Auth signup, verification resend, sign-out, password reset and preservation of the Firestore ban after reset. Firestore tests covered profile privacy, role escalation denial, owner isolation, photo limits and writes, exact sport-count deltas, concurrent catalogue edits, booking conflicts, ledger changes, rescheduling, warnings, deposits, ratings and Admin removal. One of 20 simultaneous bookings succeeded. Exactly one operation succeeded in a separate Customer booking versus owner block race. The exact 24-hour cutoff also passed in the Flutter domain tests. [Emulator tests](backend_test/firebase.test.mjs), [Flutter regression tests](test/demo_repository_test.dart), [Photo tests](test/field_photo_test.dart)

## Hosted SDK walkthrough

All three existing QA roles signed in. The owner created a facility and field, configured the schedule and price, and replaced the photo. Firestore rejected removing the sport while its field existed and rejected writing the image as a Customer. The Customer found the field, booked a slot, received automatic confirmation, and rescheduled the booking. A competing reservation was denied. The earlier slot was released and the next slot reserved. Both parties received the events, the owner could view contact details, and authorized Admin moderation prevented the Customer from accessing restricted data until restored. A recreated signed-in client read back the same reservation, favorite and replacement photo. [Hosted evidence](verification/firebase-final-hosted.json)

## Edge and Android coverage

The production welcome screen was inspected in Edge at desktop width. The isolated app showed Customer discovery, persisted saved-field data, field details and gallery, EGP price, date and time selection, automatic confirmation, booking history after refresh and the confirmation inbox. The booking confirmation was also reviewed at a 400-pixel phone viewport. The Field Owner saw that same booking and the Customer contact, with the dashboard totals derived from stored records. The owner session restored after reload and successfully signed out. Admin sign-in after the switch, account listing, ban and restoration, field listing and the unavailable removal action for an unrated field were also verified. [Desktop screenshot](verification/final/welcome-desktop.jpeg), [Phone screenshot](verification/final/booking-confirmed-phone.png)

Measured contrast for the existing palette was 7.16:1 for white on primary green, 12.47:1 for deep green on lime, 5.84:1 for muted text on the canvas and 5.12:1 for the placeholder color on white. Image overlays, a full screen-reader session and Android input methods still need separate checks.

The final browser photo retest used a local bundled JPEG in the Owner’s file chooser. The selected image appeared in the editor, saved through Flutter and appeared in the field-management screen after the write. The hosted SDK independently verified persisted replacement bytes and Customer retrieval after client recreation.

`flutter devices` found desktop and web targets only. No physical Android execution or real mailbox test was performed. Hosted SDK checks and browser emulation do not establish physical-device behavior.
