# VERTEX Mobile final verification

## December 14, 2026 manual QA follow-up

The follow-up covers direct sign-in, phone validation, resilient Firebase feeds, field photos and eligibility, amenities and location selection, booking availability and consecutive-slot reservations. See the [manual QA report](MANUAL_QA_FIXES_REPORT.md) for the 16 findings, current release evidence, physical-device status and hosted approval gates. The approved SRS counts and eight-course-lecture baseline are preserved.

Hosted cleanup removed 54 approved Firestore documents and four temporary Auth accounts. The final hosted inventory contains one Auth account and one Firestore user profile with the Administrator role. Firebase accepted the password-reset request. Private password entry and Administrator sign-in remain pending. [Final hosted inventory](verification/manual-qa-hosted-final.json)

The section below records the earlier audit and its original evidence.

## Previous audit


The final audit fixed the facility supported-sports gap in Flutter and Firestore, deployed the tested rules to `vertex-82993`, and backfilled both existing facilities. The project remains on Spark. The [SRS matrix](SRS_COVERAGE.md) records the result for each of the 47 functional requirements, 14 non-functional requirements, 45 use cases and six actors. The [course mapping](COURSE_COVERAGE.md) covers all eight lectures and links their concepts to application features.

## Issues and corrections

| Issue and cause | Correction and evidence |
| --- | --- |
| A direct facility edit could drop a sport used by an existing field. The old rules validated the list shape without validating existing assignments. | Facility sport counts now change with the associated field in an atomic write. Rules verify the exact delta on both documents and reject concurrent results that violate the invariant. The approved rollout deployed these rules, backfilled the two legacy facilities and verified zero facilities pending afterward. |
| Ordinary gallery photos could be selected and then fail when saved because both pickers accepted larger images than Firestore allowed. The first resize implementation also used image metadata getters unsupported on web. | The Flutter app uses the platform-supported codec with a target-size callback and produces JPEGs within 200 KB. Invalid images are rejected at selection. Firestore limits each field to three photos and restricts writes to the owning account. Hosted photo replacement and Customer retrieval passed after reauthentication. [Flutter codec API](https://api.flutter.dev/flutter/dart-ui/instantiateImageCodecWithSize.html) |
| Delayed owner saves could accept repeated taps and create duplicate submissions. The editor buttons remained active during the request. | Facility and field editors now guard requests and show a saving state. The field editor also prevents changes to its photo list while submitting. |
| Some inputs reached Firebase before users saw the authoritative limits. An oversized name could create an Auth identity before the required profile write failed. An oversized slot could pass the editor despite a shorter opening window. | Registration and profile editing validate the supported name length. Profile editing checks phone length. The field editor checks that the slot duration fits every open day. |
| FlutterFire web release mode could restore an emulator session before its emulator connection was set up, then send a request with the demo configuration to the standard Auth endpoint. | An explicit emulator run on web now requires debug mode, where FlutterFire restores the emulator origin before Auth. Production web and Android normally use the hosted configuration. [FlutterFire web Auth changelog](https://pub.dev/packages/firebase_auth_web/changelog) |

## Release evidence

- Flutter analysis found no issues. All 23 Flutter tests and 10 Firebase emulator scenarios passed. Booking contention, slot overlap, warning counters, protected ratings, deposit deadlines and catalogue consistency were exercised. [Test results](TEST_RESULTS.md)
- The authorized hosted run verified three role sign-ins, creation, discovery, atomic confirmation, conflict rejection, reschedule, slot release, both inboxes, restricted access, restoration, and persistence after recreating the Firebase client. [Final hosted evidence](verification/firebase-final-hosted.json)
- The production desktop welcome and isolated app’s phone-width booking confirmation retain the original VERTEX mark, approved green and lime palette and responsive layout. [Frontend report](FRONTEND_REPORT.md), [desktop screenshot](verification/final/welcome-desktop.jpeg), [phone screenshot](verification/final/booking-confirmed-phone.png)
- The Android debug APK for `com.vertex.vertex` passed v2 signing and content verification. Physical Android and Android photo-picker execution are pending because no Android device or AVD was available. [Debug APK](build/app/outputs/flutter-apk/app-debug.apk), [APK verification data](verification/final/apk.json), [USB installation instructions](RUN_INSTRUCTIONS.md)

## Remaining constraints

- **FR44** account-status email is blocked on the current hosted setup. Verification resend and password-reset links were exercised in the Auth emulator. Live mailbox delivery was outside the approved test scope. In-app booking notices and Firestore restrictions work independently of mail.
- A Spark-compatible next option would keep Firebase on Spark and use an already authorized external scheduled worker with an approved sender. Configuration would require a confirmed sender identity, a restricted worker identity, a rules-validated outbox keyed by event and recipient, fixed templates for manual ban, unban and automatic ban, server-side secret storage, and a delivery test approved for an owner-controlled mailbox. Firebase’s own Trigger Email extension requires Blaze and SMTP credentials. No mail service or outbox was enabled in this audit. [Firebase extension plan requirements](https://firebase.google.com/docs/extensions/install-extensions), [Trigger Email setup](https://firebase.google.com/docs/extensions/official/firestore-send-email)
- Physical Android, the complete browser and device compatibility matrix, hosted standard-broadband timings, sustained load, uptime and production recovery were not independently verified. The SRS matrix identifies narrower coverage for individual workflows and external navigation.
