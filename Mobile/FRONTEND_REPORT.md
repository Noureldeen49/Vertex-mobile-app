# VERTEX frontend implementation

VERTEX Mobile implements the approved 47-requirement baseline as a Flutter frontend for Android and web. The supplied final V2 use-case mapping, revised requirements table, diagrams, presentation and eight lectures guided the implementation. The mobile theme follows the original web application branding shown in the supplied screenshots. Demo venue images are generated illustrations of fictional listings.

## Why the owner saw orange

The earlier branding pass updated and verified the Flutter source in development mode. Its report recorded that the static export in `build/web` still predated that pass. A browser can receive the new favicon independently of the Flutter JavaScript and assets that render the screens. That version mismatch explains how a green favicon and the orange UI could appear together.

The old browser session and exact cache entries were unavailable during this audit, so the browser's specific cache or service-worker contribution could not be established. The current Flutter sources, shared theme, splash, logo widget, screen colors, web metadata and launcher resources were checked for the old orange color, triangle mark and duplicate theme definitions. The release was rebuilt from a clean workspace with offline-first service worker registration disabled, then reopened at a dedicated localhost origin.

## Original branding

The [Flutter wordmark](assets/branding/vertex-lockup.png) is a pixel-for-pixel crop of the original mark and lowercase wordmark from the supplied login screenshot, `codex-clipboard-311ec7ab-4da4-4629-a793-fb2f94541e36.png`. The lockup uses the rectangle `(160, 134, 320, 179)` in the source PNG. The Android launcher icons, web icons and favicon use the original square mark from `(160, 134, 205, 179)`, resized for each platform. The maskable web icons add white safe-area padding. The same unaltered lockup appears in the Flutter splash, authentication, header, Android launch background and web loading screen.

| Use | Exact HEX used | Source |
| --- | --- | --- |
| Primary green | `#146442` | Original mark and solid landing and login buttons |
| Lime accent | `#D2F45A` | Landing headline, hero button and original mark |
| Deep green | `#12281F` | Administrator sidebar in the SRS screenshot |
| Pale green | `#E9F5E8` | Registration controls in the SRS screenshot |
| Muted green surface | `#EEF3ED` | Administrator table in the SRS screenshot |
| Main text | `#18211B` | Login heading |
| App canvas and white surfaces | `#F8FAF7`, `#FFFFFF` | Landing canvas, Discover canvas and login surfaces |
| Supporting text | `#57655D`, `#45554C`, `#607267` | Login description, landing navigation and login placeholder text |
| Field borders | `#CBDACC` | Login input outline |

The supplied PNGs and SRS material provide rendered color values. A standalone logo master, formal palette file and verified UI font names or font files were unavailable. The [central Flutter theme](lib/theme/vertex_theme.dart) preserves the existing font family and uses the reference typography hierarchy. The original wordmark lettering comes directly from the cropped artwork.

## Workflows corrected

- **Customer discovery and booking** now carries filtered Cairo dates and times into field details and lets the customer clear the time restriction. The date picker uses its supported calendar range, without a one-year booking rule. Deposit terms include an estimated local deadline before confirmation and the exact deadline afterward. The demo confirms availability and the deposit constraint against the same confirmation timestamp.
- **Customer reservation management** now keeps a reschedule preview scoped to its reservation owner and field. Listings that can no longer take a replacement booking display the reason in reservation details. If an early cancellation dialog crosses the 24-hour boundary, the app asks again with the late-warning terms. The first two late cancellations show the updated count, and the third clears protected access.
- **Field owner** dashboard rows now open the selected reservation directly, including authorized customer contact and the overdue unpaid-deposit action. Facility details display the supported sports separately from bookable fields.
- **Administrator** moderation details now show the facility address, map coordinates, sports and amenities alongside field rating thresholds and listing state.

## Demonstration

- **Player** searches and filters football and padel venues, opens the gallery and directions, saves fields, selects an available slot, and receives immediate confirmation. The bookings area supports rescheduling, cancellations, reviews, and agreed deposit terms. Notification and profile controls are available throughout the signed-in experience.
- **Field owner** views activity by facility and booking status, registers and edits facilities, and configures fields, photos, sports, formats, prices, weekly hours, deposits and rules. Owners can manage slot blocks and cancel an overdue unpaid reservation after confirming its status with the venue.
- **Administrator** reviews accounts and field ratings, restricts and restores accounts, and removes eligible listings while retaining reservation history. Public registration allows the player and field-owner roles.

## Implementation choices

The typed repository sits between screens and demo data. Local widget state handles forms, selection and navigation. A shared Listenable refreshes related screens when reservations, notifications or account access change. Reservations capture agreed prices, venue address, football format and applicable deposit terms. Availability is generated in Egyptian local time from weekly hours and blocked slots while checking overlaps against existing reservations.

The demo dataset includes fictional venues and internally provisioned sample accounts. It stores changes in memory and uses local simulation for email verification and password reset. Currency is displayed in EGP, with a per-slot price and venue deposits shown separately.

Weekly availability uses one opening window per weekday. Owners can close individual days and block individual slots for date-specific exceptions.

## Firebase integration boundary

Firebase Auth and server-side authorization are required for real credentials, verification, reset links and remote account restrictions. Persistent records and uploaded photos require Firestore and storage. A server-side transaction must arbitrate bookings across clients. Account status emails, multi-device notifications, production security, backups and load verification remain backend work. Deposits and payments occur with venues outside VERTEX.

## Automated verification

- `flutter clean`, `flutter pub get`, `dart format lib test` and `flutter analyze` completed on Flutter 3.50.2 and Dart 3.14.2. Static analysis reported zero issues.
- `flutter test` passed all 21 tests, including ten added coverage cases. The overlap test sends 20 contenders to a single in-memory repository. See the [requirement matrix](SRS_COVERAGE.md) for test-to-rule mapping.
- `flutter build web --no-web-resources-cdn --pwa-strategy=none` produced the release in `build/web`. The built favicon and bundled Flutter wordmark match the source assets byte for byte. The HTML references the original loading wordmark and the compiled bootstrap omits offline-first registration.

## Microsoft Edge release verification

The rebuilt release was served at [the loopback preview](http://127.0.0.1:8787) and opened in fresh Microsoft Edge sessions. The review used a 390 × 844 phone viewport and a 1280 × 850 desktop viewport.

| Evidence | Actions exercised |
| --- | --- |
| E-A | Form validation, password reset through the demo link, sign-in with the new password, public registration, email verification simulation and role routing |
| E-P | Search and filter, favorites, gallery, external navigation handoff with saved coordinates, confirmation, reschedule, early cancellation, completed-booking rating, notification inbox and profile editing |
| E-O | Owner overview, facility editor save, field creation with a decimal price, local photo upload and replacement, field deactivation, slot block and unblock, and the reservation list |
| E-M | Registered accounts, field removal eligibility, removal of an eligible field, owner ban and unban, and sign-out |

Screenshots of the final release

- [Welcome on desktop](verification/welcome-desktop.png) and [welcome on phone](verification/welcome-phone.png)
- [Customer on phone](verification/player-phone.png), [Customer on desktop](verification/player-desktop.png) and [phone filters](verification/player-filters-phone.png)
- [Field Owner on phone](verification/owner-phone.png), [Field Owner on desktop](verification/owner-desktop.png) and [owner facilities](verification/owner-facilities-phone.png)
- [Administrator on phone](verification/admin-phone.png), [field moderation](verification/admin-moderation-phone.png) and [removal confirmation](verification/admin-confirmation-phone.png)

The map check verified the destination handoff. Physical Android execution and browsers other than Edge were outside this release verification. The supplied material identifies the original rendered wordmark and palette. The existing font family remains the typography baseline because no verified source typeface was supplied.

## References

- [Approved V1 requirements](../updates/Vertex_V1_Final.docx)
- [Approved V2 use-case mapping](../updates/Vertex_V2_Final.docx)
- [Vertex Documentation, revised requirements in §2.5](../updates/Vertex%20Documentation.docx)
- [Final project presentation](../updates/Vertex_Final_Presentation_Animated.pptx)
- [Functional requirements coverage](SRS_COVERAGE.md)
- [Eight-lecture course coverage](COURSE_COVERAGE.md)
## Final release follow-up

The final audit retained the brand and navigation and added owner-editor saving states, in-form validation and photo resizing. The earlier screenshots and fixture walkthroughs document the original storefront and role layouts. Current Edge screenshots, backend-connected UI checks and pending device coverage are in the final report. [Final verification](FINAL_VERIFICATION_REPORT.md)

