# VERTEX Mobile manual QA corrections

December 14, 2026, Cairo. The working tree contains the 16 corrections below. The release uses the original logo, palette, Firebase project and role routing. The approved academic baseline remains 47 functional requirements, 14 non-functional requirements, 45 use cases, six actors and eight course lectures. [SRS audit](SRS_COVERAGE.md) · [Course coverage](COURSE_COVERAGE.md)

## Corrections and findings

| ID | Finding and result |
| --- | --- |
| UI-01 | The welcome screen required a second tap to reach authentication. The splash now leads to VERTEX Sign In with email, password visibility, password reset and the create-account action. Existing verified sessions restore to the appropriate role. |
| UI-02 | Signup wrote an empty phone and profile editing accepted arbitrary text. Player and owner signup and editing now validate phone numbers and save a canonical international number. Egyptian mobile and landline input, Arabic numerals and international dial prefixes are supported. Existing accounts can add or correct their number on the Profile tab. The rules enforce the canonical shape on creation and profile edits while preserving unrelated actions for legacy profiles. |
| UI-03 | Registration now requires a matching confirmation and has an independent visibility control. The Flutter regression covers a mismatch followed by successful owner registration. |
| BUG-01 | Case-sensitive sport decoding ran across whole query results. A malformed record could abort session feeds. Known sport case variants decode to the canonical sport. Unknown roles, restrictions and booking statuses fail validation. Catalogue, booking, calendar, inbox and review decoding isolate individual records, and live updates can restore corrected records. A corrupt calendar fails closed for its field. |
| BUG-02 | Session and data failures shared the same connectivity message. Authentication, permissions, unavailable services, missing profiles and unreadable records now have distinct feedback. Listing errors can be retried without treating a malformed listing as a lost session. Debug output contains the component and category without document values or credentials. |
| BUG-03 | Two hosted QA records reference the same bundled venue asset. The two uploaded Firestore photos have different byte hashes. The app now displays per-field uploads or a sport-specific graphic labelled as a placeholder. A replacement carries its own image bytes and appears on the next field snapshot. |
| BUG-04 | One hosted Padel test record retained a football format. Padel cards and details suppress football formats, including legacy values. Filtering uses the decoded sport. Actual stored sports and owner uploads were left for owner review. |
| BUG-05 | The hosted snapshot has four field documents. The active QA field ending in `mxmi8odc` is saved as `padel`, while its linked same-owner facility lists only `football`. The field fails the supported-sport check, even though the owner is active and the field has a price and schedule. Three of four current listings meet the unfiltered catalogue criteria, consistent with the reported one-record discrepancy in the earlier three-record snapshot. Owner and facility relationships, moderation statuses and schedule-based filters remain enforced. |
| UI-04 | Field Details now has a dedicated Amenities heading with service icons and the actual saved values. Facilities without amenities show a concise empty state. |
| BUG-06 | The Directions URL already read latitude then longitude from Firestore. The manual facility `nour` stores latitude `31` and longitude `30`. The app can open that exact point, but the intended entrance cannot be inferred from those values. Missing, out-of-range and zero-pair coordinates now suppress navigation and prompt the user to use the full address. An automated check verified destination ordering with the Cairo Tower coordinate pair. |
| BUG-07 | A missing calendar response was rendered as an empty result. Field Details now distinguishes loading, available, empty and failure. Results are keyed by Cairo date and replaced listeners cannot update the active request. A server-confirmed snapshot is required before reporting empty availability. |
| FEATURE-01 | Players choose a start and then a number of consecutive available slots. The confirmation shows the date, start and end, duration, count, per-slot and total price, and deposit terms. A single booking and transaction cover the entire interval. The rules protect the authoritative total and ledger, and cancellation releases the full interval. Rescheduling preserves duration and archived terms, and a failed move leaves the original reservation intact. This is an owner enhancement separate from the academic SRS. |
| UI-05 | My Bookings shows a field thumbnail or sport placeholder and retains the date, time range, duration, total, status and access to supported booking actions. Booking history remains usable after a listing is removed. |
| UI-06 | The owner editor now supports pan, zoom, pin selection and repositioning, with tile loading, retry and restored coordinates on edit. The Flutter implementation targets Android and web and requires no location permission. [OpenStreetMap tile usage policy](https://operations.osmfoundation.org/policies/tiles/) |
| UI-07 | The editor shows Full Address with a street-level example. The existing Firestore address field remains in use. |
| UI-08 | The editor offers ten named amenity options as selection chips. Existing custom entries remain available on edit. Amenities retain their existing array structure, with room for up to 16 selections under the updated rules. |

## Verification

- **Flutter**. Formatting completed, analysis reported no issues and all 31 tests passed. The web and Android debug builds passed. The rebuilt web preview opened directly to the branded Sign In form.
- **APK verification**. Android build tools verified the v2 signature, `com.vertex.vertex`, minimum SDK 24 and ARM64, ARMv7 and x86-64 support. The Android resources and Flutter kernel both identify `vertex-82993`. The build used the default hosted configuration and supplied no emulator define. SHA-256 `1A15783E4215A0FD683323F26AA0A2FEF07111788CF225E3E47CBE71A12F01A3`. [Download the debug APK](build/app/outputs/flutter-apk/app-debug.apk)
- **Firebase emulators**. All 13 scenarios passed. The regression suite exercises registration, email-link flows, profile privacy, role-escalation denial, ownership, catalogue and photo writes, reservation races, blocked intervals, totals, cancellations, rescheduling, warning thresholds, deposits and ratings. The new multi-slot checks use 90-minute slots and verify 270 minutes at EGP 1,725, full ledger release and rollback on a blocked destination. [Integration and rules scenarios](backend_test/firebase.test.mjs)
- **Hosted**. The owner approved a Firestore-rules-only deployment. The end-to-end SDK rerun passed a three-slot EGP 1,725 booking, conflict rejection, rescheduling, full release on cancellation, both inboxes, private data authorization, role escalation denial, ban and restore, photo replacement and persistence after a fresh client. [Hosted regression evidence](verification/firebase-manual-qa-hosted.json)
- **Hosted read-only**. All three existing verified QA roles signed in to `vertex-82993`. Role profiles, owner-scoped facility reads, Player catalogue access, Administrator user reads and denial of a Player user-list query passed.
- **Physical Android**. Flutter and ADB identified no attached Android device on repeated checks. Physical app installation, launch, maps, mailbox delivery, the exact late-cancellation boundary, ratings and the permanent Administrator login require device or mailbox verification as applicable.

## Hosted inventory and proposed cleanup

The initial recursive inventory found five Auth accounts and 38 Firestore documents in the sole `(default)` database. The two hosted regression runs created 17 more tracked QA documents, giving a pre-cleanup total of 55. The first hosted run reached booking and rescheduling and then stopped when the test harness used a closed client. The corrected rerun passed all steps. The owner confirmed the otherwise unclassified owner of `nour` and `ghh` was temporary QA data. No unknown records or missing parents appeared in the final pre-cleanup inventory. Images are Firestore bytes held by their field documents. The project-wide Cloud Storage list confirmed zero buckets. [Exact inventory and proposed deletion paths](verification/manual-qa-hosted-inventory.json)

| Hosted scope | Before cleanup | Deleted | Verified remaining |
| --- | ---: | ---: | ---: |
| Auth identities | 5 | 4 | 1 |
| Booking events | 12 | 12 | 0 |
| Bookings and owner holds | 10 | 10 | 0 |
| Calendars | 9 | 9 | 0 |
| Facilities | 6 | 6 | 0 |
| Fields and embedded photos | 6 | 6 | 0 |
| Owner directory | 2 | 2 | 0 |
| User profiles | 5 | 4 | 1 |
| Favorites | 5 | 5 | 0 |
| **Firestore documents** | **55** | **54** | **1** |

After the owner approved the exact inventory, the preflight confirmed the project, all 54 Firestore document versions and the four QA Auth UIDs. A version-checked atomic Firestore commit deleted the 54 approved documents, including the favorites subcollections. Firebase confirmed deletion of the four approved Auth accounts. A fresh recursive inventory found one user profile, one matching Auth identity and zero orphaned parents. No facilities, fields, bookings, booking events, calendars, owner directory entries, favorites or other QA records remained. [Final hosted counts](verification/manual-qa-hosted-final.json)

The cleanup and profile-update operations targeted only `vertex-82993`. The project still has billing disabled, one registered Android app, one registered web app, five Firestore indexes, the deployed Firestore rules, and the Email/Password provider. [Approved pre-cleanup inventory](verification/manual-qa-hosted-inventory.json)

## Permanent Administrator and email

The existing verified identity and its matching profile were preserved. After cleanup, trusted Firebase administrative tooling converted the profile to canonical role `admin`, verified that the account is active and set the warning count to zero. Firebase accepted the password-reset email request for the owner's verified mailbox. Password entry and a fresh sign-in through the normal VERTEX screen are awaiting the owner's private action. The hosted regression separately verified Admin access and denied role escalation by an ordinary account.

FR44 remains open for manual ban, manual unban and automatic ban email delivery. Firebase Cloud Functions and the Trigger Email extension require Blaze. A Spark-compatible path would require a trusted external worker, restricted credentials and an authorized sender, followed by real delivery tests. The existing Firebase verification and reset flows were exercised with the Auth emulator. The prior physical receipt of both emails was reported by the owner. [Firebase Functions pricing requirement](https://firebase.google.com/docs/functions/faq-and-troubleshooting?hl=en) · [Trigger Email prerequisites](https://firebase.google.com/docs/extensions/official/firestore-send-email)
