# VERTEX Firestore schema

The Firebase Authentication UID identifies an account. Firestore uses the same UID for its profile and role. Passwords and email action codes belong to Firebase Authentication. Android and web use `vertex-82993` and its default Cloud Firestore database in Frankfurt (`europe-west3`).

| Path | Stored data and access |
| --- | --- |
| `users/{uid}` | Name, sign-in email, phone, role, verification display flag, ban, warning count, optional latest warning and inbox read timestamp. Self and admins can read profiles. Customer and owner roles are self-selectable at signup. A trusted operator provisions admins. Rules check email verification from the Auth token. |
| `users/{uid}/favorites/{fieldId}` | Owner-scoped to the current Customer account. A server timestamp records when it was saved. Removing a favorite deletes this document. |
| `ownerDirectory/{uid}` | Contains only active status. Registration and Admin ban or unban update directory status with the corresponding profile in the same commit. Customer catalogue queries are scoped to active owners. |
| `facilities/{facilityId}` | Owner ID, address, governorate, district, coordinates, amenities and supported sports. `sportCounts.football` and `sportCounts.padel` count assigned active and inactive fields. `sportChange` identifies the field whose creation, reassignment or removal changed the counts in the same commit. |
| `fields/{fieldId}` | Facility and owner IDs, one supported sport, football format, price, weekly hours, duration, rules, optional external deposit terms, photos, listing status, rating count and sum. An owner can deactivate a field. An Admin can mark it removed when the rating threshold is met. Existing records are retained. |
| `bookings/{bookingId}` | Confirmed or cancelled reservation or owner time block. Times are Firestore timestamps. Agreed terms and customer contact are copied at confirmation. Customer booking reads are scoped to the Customer and owning venue. Booking history is retained, including cancellations. |
| `calendars/{fieldId}_{civilDateMillis}` | Anonymous occupancy mask for one field and Cairo date, with the last booking ID and change time for transaction validation. The mask uses `0` for free, `1` for a reservation and `2` for a block. Real-minute coordinates handle Cairo clock changes. It contains no customer contact or reservation price. |
| `bookingEvents/{bookingId}_{revision}` | Reservation confirmation, rescheduling, cancellation and late-cancellation events, with member UIDs, field display name, slot and event time. Each event is readable by the Customer and owner. The inbox shows up to 100 events and uses a per-profile read watermark. |
| `ratings/{bookingId}` | One record for an eligible completed booking, with field ID, stars, comment and timestamp. The transaction marks the booking rated and increments the field's rating count and sum. The details page shows up to 50 recent reviews. |

## Transactions and rules

Facility creation begins with zero sport counts. A field creation, sport reassignment or eligible Admin removal requires an atomic change to the exact affected counters. Firestore compares the previous and resulting field and facility documents with `get()` and `getAfter()`. It rejects counter-only writes, unsupported sports, missing count changes, stale updates and a facility edit that drops a sport with a positive count. An inactive field still contributes to the counts. Admin removal changes the status and decrements the count while retaining the field and booking history. [Firestore rules](firestore.rules), [Firebase atomic write rules](https://firebase.google.com/docs/firestore/security/rules-conditions)

The approved rollout released the new rules before backfilling the two legacy facilities. Legacy membership changes require the new counters and therefore fail closed during backfill. The trusted script validates every active or inactive field’s facility reference and sport, checks the active rules source, and writes only `sportCounts` and `sportChange` under each facility’s update-time precondition. The read-back found zero outstanding facility counters, including the new hosted QA facility. [Backfill script](backend_test/backfill_facility_sports.mjs)

Booking, blocking, rescheduling and cancellation transact on the calendar and booking together. Customer reservations also write the corresponding event. A late cancellation adds the warning in the same commit and applies an automatic ban on the third warning. Rules validate time and permissions on the server, require the exact ledger slice transformation, and cross-check the resulting documents with `getAfter()`. Rescheduling preserves agreed terms and releases the previous interval only if the new slot succeeds. Existing reservations are retained when availability or listing status changes.

The rules use actual elapsed time for the 24-hour cutoff. Cairo civil dates govern slot display, recurring hours and the daily calendar ID. Firestore checks its copy of Egypt's daylight-saving rules, which would need updating if the legal clock schedule changes.

Photos use Firestore byte values or approved bundled assets. New images are decoded and resized to JPEG before the owner can save them. Each field can store up to three photos of at most 200 KB each. The bytes travel with the field document, which suits the project’s small catalogue and increases reads as the catalogue grows. [Photo preparation](lib/services/field_photo.dart)

## Indexes

The five deployed composite indexes cover `fields` by owner and status, separate Customer and owner `bookings` by start time, `bookingEvents` by member and event time, and `ratings` by field and creation time. The daily calendar query and Admin name ordering use Firestore single-field indexes. Masks, photos and free-text field rules are excluded from indexing. [Index configuration](firestore.indexes.json)


## Manual QA additions

- New Player and Field Owner profiles store a canonical international phone number such as `+201012345678`. Self-service changes to name or phone require a valid resulting phone. Legacy profiles may still restore sessions and use unrelated profile actions such as marking notifications read. The existing customer phone snapshot in a booking remains visible only to authorized booking participants. User-profile reads remain self-service and Administrator only.
- A contiguous reservation uses one booking document, with the existing start/end, Cairo civil day, revision, booking events, and minute-range calendar offsets. A multi-slot record additionally stores `slotMinutes` and `unitPrice` at confirmation. Historical one-slot records use the archived total price and interval. Rescheduling retains the full elapsed duration and the archived price and deposit terms. The new start must fit the current field schedule.
- A transaction reads and updates one calendar for a same-day change or both calendars for a move across days. The ledger still represents each occupied minute and validates clearance and insertion. Rules validate slot alignment, divisibility, schedule limits, ownership, eligibility, exact pricing and extent on each write. No index or bulk data migration is required.
- Field photo uploads remain inline Firestore bytes under the owning field. The previously allowed stock asset references display as sport-specific placeholders. Facility coordinates and amenities retain their field names and existing types. Facilities accept up to 16 amenities so the ten standard choices can coexist with custom values.
- The owner approved and the Firebase CLI deployed the checked-in rules to the VERTEX project. No index change or bulk migration was required. [Manual QA report](MANUAL_QA_FIXES_REPORT.md)
