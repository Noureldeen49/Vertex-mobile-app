# VERTEX Firebase backend report

The final audit has superseded the initial counts and hosted evidence below. The facility-sport invariant is now deployed and both legacy facilities were backfilled. The new hosted QA run also verified overlapping booking rejection, rescheduling, slot release, photo replacement and persistence after recreating the Firebase client. [Final verification](FINAL_VERIFICATION_REPORT.md), [Latest hosted evidence](verification/firebase-final-hosted.json)

The existing Flutter app now uses Firebase Authentication and Cloud Firestore for Customer, Field Owner and Administrator workflows. The production path uses the FlutterFire-generated Android and web configuration for `vertex-82993`. It retains the VERTEX wordmark, typography, layouts and approved theme colors `#146442`, `#D2F45A`, `#12281F` and `#F8FAF7`. The in-memory repository is a Flutter test fixture. [Application entry point](lib/main.dart), [Firebase repository](lib/services/firebase_repository.dart), [Theme](lib/theme/vertex_theme.dart)

## Hosted Firebase setup

With the owner’s approval, the signed-in Firebase CLI registered Android app `com.vertex.vertex` and the web app, and the default Firestore database was created in Frankfurt (`europe-west3`). Standard Firebase Authentication was initialized using **Authentication → Get started** in the Firebase Console. Email/Password was enabled and verified through the authenticated API. A final read-back confirmed billing was disabled and all five composite indexes were ready. The rules were tested in the isolated emulator and deployed to `vertex-82993`. [Project console](https://console.firebase.google.com/project/vertex-82993/overview), [Rules](firestore.rules), [Indexes](firestore.indexes.json)

The authorized test Customer, Field Owner and Admin have dedicated `.test` identities. A trusted operator created the Admin profile with the role `admin`. Public signup offers Customer and Field Owner. The test venues, fields and associated data are labeled `VERTEX QA`. The evidence file contains the exact record IDs and account identifiers from the successful run. Credentials are in `.local/firebase-test-accounts.clixml` under Windows account encryption. Git ignores `.local`. [Hosted smoke evidence](verification/firebase-hosted-smoke.json)

To provision another Admin, a trusted Firebase project operator creates or identifies the intended Firebase Auth UID, confirms that the intended email is verified and creates the matching `users/{uid}` profile with `role: 'admin'` through trusted Firestore access. The profile includes name, email, phone, `banned: false`, `warnings: 0` and a creation timestamp. Client rules prevent users from granting themselves that role.

## Implementation and verification

The app connects signup, login, verification, reset and session routing to Firebase Auth. Firestore persists the catalogue, separate facilities and fields, profiles, favorites, bookings, ratings, slot blocks and reservation inbox events. Booking mutations are atomic and use server time for eligibility. Confirmed booking terms are stored as snapshots. The backend rejects overlapping holds even when their start times differ. Rating-based removal keeps confirmed and historical records. [Firestore schema](FIREBASE_SCHEMA.md)

| Check | Result |
| --- | --- |
| Flutter dependencies and formatting | `flutter pub get` and `dart format lib test` completed. |
| Flutter static analysis and regression tests | Zero analysis findings and all 21 existing tests passed. |
| Auth and Firestore emulator suite | All seven scenarios passed. Coverage includes 20 competing booking requests with exactly one confirmation, different-start overlap, private data and role checks, reschedule, cancellation, external deposits, restriction and warning reset, rating eligibility, realtime events, and photo byte storage and replacement. |
| Test harness dependencies | `npm audit` reported zero vulnerabilities after pinning the patched gRPC dependency used by the emulator test harness. |
| Hosted Firebase test | Verified sign-in for the three roles, creation and editing by the Field Owner, Customer discovery and persistence after reauthentication, atomic booking, owner contact access, both inboxes, unauthorized operation rejection and Admin ban and restoration. |
| Web release and Edge visual review | `flutter build web` succeeded. Welcome and sign-in rendered on the new loopback origin in Edge at desktop width and in a 400-pixel phone viewport. The hosted workflow checks used Firebase client SDK sessions. |
| Android debug APK | `flutter build apk --debug` completed. Android SDK tools verified the signature, package `com.vertex.vertex` and Internet permission. The APK includes ARM64, ARMv7 and x86-64. No Android device or configured emulator was available for execution. [Debug APK](build/app/outputs/flutter-apk/app-debug.apk) |

The final audit rebuilt this APK path. The current artifact’s verification is in the [final test results](TEST_RESULTS.md).

## Limitations and unverified items

- **FR44 account-status email** remains blocked on the current infrastructure. Restrictions and late-cancellation inbox warnings work. A trusted outbound mail service is needed for ban and unban emails. Firebase Auth handled verification and password-reset links in the emulator. Real mailbox delivery was outside the approved hosted test.
- **FR12 supported sports** was addressed in the final audit. Firestore now prevents facility changes that would leave an active or inactive field assigned to an unsupported sport, including concurrent writes. Use the final app build for membership changes. [Firestore schema](FIREBASE_SCHEMA.md)
- Owner gallery photos use Firestore with up to three images of 200 KB each. The final app resizes them before saving, and the final hosted QA confirmed replacement and subsequent Customer retrieval. The physical Android file-picker walkthrough remains pending.
- Physical Android, full authenticated screen walkthroughs in Edge, broad browser compatibility, target-load timings, uptime and production recovery are pending. The SRS matrix records the verification boundary for all 47 functional and 14 non-functional requirements. [SRS coverage](SRS_COVERAGE.md), [Eight-lecture mapping](COURSE_COVERAGE.md)
