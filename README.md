# VERTEX — Sports Field Booking System

VERTEX is a cross-platform Flutter application for discovering, booking, and managing **football pitches** and **padel courts** in Egypt. It provides dedicated workflows for **Players (Customers)**, **Field Owners**, and **Administrators**, backed by **Firebase Authentication** and **Cloud Firestore** on the Firebase Spark plan.

> **Project ID:** `vertex-82993` (default Firestore database in `europe-west3`, Frankfurt)  
> **Android Package:** `com.vertex.vertex`  
> **Currency & Time Zone:** Prices in **EGP**, scheduling in **Cairo local time (`Africa/Cairo`)**

---

## Key Features

- **Unified Branded Authentication** — Email/password sign-in, public registration for Player and Field Owner accounts, email verification, password reset, canonical Egyptian/international phone validation, and persistent role-based session routing.
- **Sports Field Discovery & Filtering** — Search and filter football pitches and padel courts by sport, governorate, district, format, date, and Cairo time slot, with venue galleries and saved favorites.
- **Interactive Location & Directions** — Field Owners pick and reposition facility entrance pins on an OpenStreetMap-powered map (`flutter_map`); Players view amenities, full addresses, and open external directions from saved coordinates.
- **Atomic Multi-Slot Reservations** — Players select a start time and consecutive available slots. Bookings, per-minute Cairo calendar occupancy masks (`calendars`), and reservation inbox events (`bookingEvents`) are committed atomically via Firestore transactions with server-enforced conflict rejection.
- **Rescheduling, Cancellations & Warnings** — Players can reschedule while preserving duration and archived booking terms. Early cancellations release slots cleanly; late cancellations (within the 24-hour cutoff) record warnings and automatically restrict accounts on the third warning.
- **External Venue Deposits** — Deposit rules and deadlines are snapshot at booking confirmation; optional deposits and payments are arranged directly with venues outside VERTEX.
- **Ratings & Moderation** — Players rate completed bookings once. Administrators can review ratings, remove eligible listings while preserving historical records, and ban/restore accounts.
- **Facility & Field Management** — Field Owners manage facilities, supported sports invariants, amenities (up to 16 chips/custom values), weekly opening hours, slot durations, pricing, slot blocks, and resized JPEG field photos (up to 3 photos, ≤ 200 KB each, stored inline as Firestore byte values).
- **In-App Reservation Inbox** — Real-time confirmation, reschedule, cancellation, and late-cancellation warning notifications for both Players and Field Owners.

### Branding & Palette

VERTEX preserves its original wordmark (`Mobile/assets/branding/vertex-lockup.png`) and visual identity across web and Android:

| Role | HEX |
| --- | --- |
| Primary Green | `#146442` |
| Lime Accent | `#D2F45A` |
| Deep Green | `#12281F` |
| Pale Green / Muted Surface | `#E9F5E8` / `#EEF3ED` |
| Canvas / White Surface | `#F8FAF7` / `#FFFFFF` |
| Primary / Supporting Text | `#18211B` / `#57655D` |

---

## Technology Stack

| Layer | Technology |
| --- | --- |
| Frontend Framework | Flutter (`Dart ^3.14.0`, `material_ui ^1.11.0`) |
| Platforms | Android (`com.vertex.vertex`) & Web |
| Authentication | Firebase Authentication (`firebase_auth ^7.1.0`, Email/Password) |
| Database | Cloud Firestore (`cloud_firestore ^7.2.0`, Spark plan) |
| Core Firebase SDK | `firebase_core ^5.2.0` |
| Maps & Location | `flutter_map 8.2.0`, `latlong2 0.9.1` (OpenStreetMap tiles) |
| Media & Utilities | `image ^4.13.1`, `crypto ^3.0.7`, `url_launcher ^6.3.2`, `web ^1.1.1` |
| Security & Rules | Firestore Security Rules (`Mobile/firestore.rules`) & composite indexes |
| Backend Testing | Node.js Test Runner, `@firebase/rules-unit-testing ^5.0.2`, `firebase ^12.19.0`, Firebase Local Emulator Suite |
| Static Analysis & Lints | `flutter_lints ^6.0.0`, `flutter_test` |

---

## User Roles

| Role | How Created | Key Capabilities |
| --- | --- | --- |
| **Player (Customer)** | Public self-registration (with email verification) | Discover and filter football & padel fields, inspect galleries/amenities/locations, save favorites, book single or consecutive slots with immediate confirmation, reschedule or cancel reservations, rate completed bookings, manage profile & phone number, view booking notifications. |
| **Field Owner** | Public self-registration (with email verification) | View facility and booking dashboards, create/edit facilities (supported sports, address, map pin, amenities), create/edit/deactivate fields (pricing, weekly hours, slot duration, deposit terms, rules, up to 3 photos), block/unblock time slots, view authorized customer contact details on bookings, cancel overdue unpaid reservations, receive booking events. |
| **Administrator** | Provisioned by a trusted Firebase project operator (`users/{uid}` with `role: 'admin'`) | Review registered user accounts and field listings, ban and restore accounts (synced with `ownerDirectory`), inspect facility details and rating thresholds, remove eligible fields while preserving booking history. |

> **Security Note:** Firestore Security Rules strictly prevent self-assigning the `admin` role or modifying protected fields (`banned`, `warnings`, `ratingCount`, `ratingSum`, occupancy masks, etc.) from client apps.

---

## Project Structure

```text
VERTEX APP/
├── .gitignore                          # Root ignore rules (Flutter, Dart, Firebase, Node, Windows, secrets)
├── README.md                           # This repository overview
├── Mobile/                             # Flutter app, Firebase config, backend tests & project reports
│   ├── android/                        # Android platform project & public google-services.json
│   ├── assets/
│   │   ├── branding/                   # Original VERTEX wordmark lockup
│   │   └── venues/                     # Bundled illustration venue images
│   ├── backend_test/
│   │   ├── firebase.test.mjs           # Auth & Firestore Emulator integration/security rules suite
│   │   ├── hosted_smoke.mjs            # Authorized hosted smoke-test harness (requires local approval & creds)
│   │   ├── hosted_inventory.mjs        # Read-only hosted Firestore/Auth inventory script
│   │   └── backfill_facility_sports.mjs# One-off sport-count backfill utility
│   ├── lib/
│   │   ├── firebase_options.dart       # FlutterFire-generated public client config (web & Android)
│   │   ├── main.dart                   # Entry point, Firebase init (hosted or emulator), auth routing
│   │   ├── models/vertex_models.dart   # Domain models (users, facilities, fields, bookings, events)
│   │   ├── navigation/role_shell.dart  # Role-based navigation shells (Player, Owner, Admin)
│   │   ├── screens/                    # UI screens (auth, discover, field_details, location_picker,
│   │   │                               #   owner, owner_editors, admin, reservations, profile)
│   │   ├── services/                   # Firebase repository, reservations, codec, photo resize/picker
│   │   ├── theme/vertex_theme.dart     # Central VERTEX theme & typography
│   │   ├── utils/egypt_time.dart       # Cairo time zone & daylight-saving utilities
│   │   └── widgets/                    # Shared reusable UI components & field cards
│   ├── test/                           # Flutter unit & widget tests (plus in-memory test fixture)
│   │   ├── support/                    # Demo data & in-memory repository (test fixture only)
│   │   ├── demo_repository_test.dart
│   │   ├── field_photo_test.dart
│   │   ├── firebase_codec_test.dart
│   │   └── widget_test.dart
│   ├── verification/                   # UI verification screenshots & hosted test evidence JSONs
│   ├── web/                            # Web shell, manifest, favicon & app icons
│   ├── firebase.json                   # Firestore rules, indexes & emulator port config
│   ├── firestore.rules                 # Cloud Firestore Security Rules
│   ├── firestore.indexes.json          # Composite Firestore indexes
│   ├── pubspec.yaml / pubspec.lock     # Flutter/Dart dependencies
│   ├── package.json / package-lock.json# Firebase emulator test harness dependencies
│   ├── analysis_options.yaml           # Dart analyzer & lint rules
│   ├── RUN_INSTRUCTIONS.md             # Detailed run, emulator & Android USB install guide
│   ├── FIREBASE_SCHEMA.md              # Collections, transactions, rules & index schema
│   ├── SRS_COVERAGE.md                 # Requirement traceability (47 FR, 14 NFR, 45 UC, 6 actors)
│   ├── COURSE_COVERAGE.md              # Mobile Applications 8-lecture mapping
│   ├── BACKEND_REPORT.md               # Firebase backend implementation report
│   ├── FRONTEND_REPORT.md              # Frontend implementation & branding report
│   ├── FINAL_VERIFICATION_REPORT.md    # Final verification summary & remaining constraints
│   ├── MANUAL_QA_FIXES_REPORT.md       # Manual QA findings, fixes & hosted cleanup record
│   └── TEST_RESULTS.md                 # Automated & manual test run results
└── updates/                            # Academic SRS documentation, UML diagrams & presentation
    ├── Vertex Documentation.docx
    ├── Vertex_V1.docx / Vertex_V1_Final.docx
    ├── Vertex_V2.docx / Vertex_V2_Final.docx
    ├── Vertex_Final_Presentation_Animated.pptx
    └── *.drawio                        # Class, Context, DFD, Activity, Sequence, State & Use Case diagrams
```

*(Non-project third-party course PDFs, local build outputs, caches, `node_modules`, and encrypted local QA credentials are excluded via `.gitignore`.)*

---

## Installation & Execution

Run all Flutter and npm commands from inside the `Mobile/` directory:

```powershell
cd Mobile
flutter pub get
```

### Run on Web (Microsoft Edge)

```powershell
flutter run -d edge
```

To build and preview the web release locally on loopback:

```powershell
flutter build web
python -m http.server 8790 --bind 127.0.0.1 --directory build/web
```

Then open `http://127.0.0.1:8790` in your browser.

### Run on Android

List connected devices or emulators and run:

```powershell
flutter devices
flutter run -d <device-id>
```

To build a debug APK:

```powershell
flutter build apk --debug
```

For USB debugging and `adb` installation instructions, see [`Mobile/RUN_INSTRUCTIONS.md`](Mobile/RUN_INSTRUCTIONS.md).

### Optional: Custom Map Tile URL

By default, the owner location picker uses OpenStreetMap tiles. You can override the tile template with:

```powershell
flutter run -d edge --dart-define=VERTEX_MAP_TILE_URL=<approved-tile-template>
```

---

## Firebase Setup

### Public Client Configuration vs. Private Credentials

| Type | Files | In Repository? | Purpose |
| --- | --- | :---: | --- |
| **Public client config** | `Mobile/lib/firebase_options.dart`, `Mobile/android/app/google-services.json` | Yes | Standard FlutterFire-generated identifiers (`projectId`, `appId`, client `apiKey`, `messagingSenderId`, `authDomain`, `storageBucket`) required to compile and connect clients to Firebase. Security is enforced by Firebase Auth and `Mobile/firestore.rules`, **not** by hiding these identifiers. |
| **Private credentials** | Service account JSON keys, Android release keystores (`*.jks`, `*.keystore`, `key.properties`), `.env` files, passwords, `Mobile/.local/firebase-test-accounts.clixml` | **No (gitignored)** | Privileged secrets that grant admin/signing access or store account passwords. Never commit these to Git. |

### Connecting to Your Own Firebase Project

1. Create a Firebase project on the Spark (or Blaze) plan and enable:
   - **Authentication → Sign-in method → Email/Password**
   - **Cloud Firestore** (default database)
2. Register your **Android** app (`com.vertex.vertex`) and **Web** app, then run `flutterfire configure` inside `Mobile/` to regenerate `lib/firebase_options.dart` and `android/app/google-services.json`.
3. Deploy the Firestore Security Rules and composite indexes from `Mobile/`:
   ```powershell
   firebase deploy --only firestore:rules,firestore:indexes --project <your-project-id>
   ```
4. **Provision an Administrator account:** Public signup only allows `player` and `owner`. To grant `admin`, verify the user's email in Firebase Auth and create `users/{uid}` with `role: "admin"`, `banned: false`, `warnings: 0`, display name, email, phone, and `createdAt` using trusted Firebase administrative access.

### Running Against Local Firebase Emulators

No production database is modified when using the isolated `demo-vertex-mobile` emulator project.

Terminal 1 (start Auth on `127.0.0.1:9099` and Firestore on `127.0.0.1:8080`):

```powershell
cd Mobile
firebase emulators:start --only auth,firestore --project demo-vertex-mobile
```

Terminal 2 (launch Flutter in debug mode):

```powershell
cd Mobile
# Web (debug build required for web Auth emulator)
flutter run --debug -d edge --dart-define=VERTEX_EMULATOR=true

# Android emulator
flutter run --debug -d <android-emulator-id> --dart-define=VERTEX_EMULATOR=true --dart-define=VERTEX_EMULATOR_HOST=10.0.2.2
```

For full schema details, transactions, and indexes, see [`Mobile/FIREBASE_SCHEMA.md`](Mobile/FIREBASE_SCHEMA.md).

---

## Testing Instructions

Run all automated checks from `Mobile/`:

### Flutter Formatting, Static Analysis & Tests

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

The Flutter test suite (`Mobile/test/`) covers domain/booking rules, Egypt daylight-saving time handling, photo resizing validation, Firebase codec parsing, canonical phone validation, and widget/UI workflows using the in-memory fixture in `Mobile/test/support/`.

### Firebase Auth & Firestore Emulator Tests

Install test dependencies once and run the rules & integration test suite:

```powershell
npm ci
npm test
```

`npm test` runs `Mobile/backend_test/firebase.test.mjs` inside `firebase emulators:exec --project demo-vertex-mobile --only auth,firestore`. It verifies signup, email verification, password reset, profile privacy, role-escalation denial, facility sport-count invariants, photo limits/isolation, booking contention races, multi-slot pricing, rescheduling, cancellation, warning thresholds, external deposits, ratings, and admin moderation.

---

## Documentation Index

- [`Mobile/RUN_INSTRUCTIONS.md`](Mobile/RUN_INSTRUCTIONS.md) — Execution, emulator, and Android USB installation guide
- [`Mobile/FIREBASE_SCHEMA.md`](Mobile/FIREBASE_SCHEMA.md) — Firestore collections, transactions, rules, and indexes
- [`Mobile/SRS_COVERAGE.md`](Mobile/SRS_COVERAGE.md) — Full SRS traceability matrix (47 FR, 14 NFR, 45 UC, 6 actors)
- [`Mobile/COURSE_COVERAGE.md`](Mobile/COURSE_COVERAGE.md) — Mapping to course lectures
- [`Mobile/BACKEND_REPORT.md`](Mobile/BACKEND_REPORT.md) — Firebase backend implementation report
- [`Mobile/FRONTEND_REPORT.md`](Mobile/FRONTEND_REPORT.md) — Frontend implementation & branding report
- [`Mobile/FINAL_VERIFICATION_REPORT.md`](Mobile/FINAL_VERIFICATION_REPORT.md) — Final verification & known constraints
- [`Mobile/MANUAL_QA_FIXES_REPORT.md`](Mobile/MANUAL_QA_FIXES_REPORT.md) — Manual QA corrections & hosted cleanup summary
- [`Mobile/TEST_RESULTS.md`](Mobile/TEST_RESULTS.md) — Automated & hosted test results

### Known Constraints

- **FR44 (Account-status emails):** Ban/unban and automatic-ban email delivery require an outbound mail service (Firebase Functions / Trigger Email extension require Blaze; Spark-compatible delivery requires an external worker with restricted credentials). In-app warnings and Firestore restrictions work independently.
- **Physical Android verification:** Device installation, physical camera/file-picker walkthroughs, and live mailbox checks are documented as pending in [`Mobile/FINAL_VERIFICATION_REPORT.md`](Mobile/FINAL_VERIFICATION_REPORT.md) and [`Mobile/MANUAL_QA_FIXES_REPORT.md`](Mobile/MANUAL_QA_FIXES_REPORT.md).
