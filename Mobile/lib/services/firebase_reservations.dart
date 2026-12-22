part of 'firebase_repository.dart';

extension _FirebaseReservations on FirebaseVertexRepository {
  DocumentReference<RecordData> _booking(String id) => _doc('bookings', id);
  DocumentReference<RecordData> _calendar(String id) => _doc('calendars', id);

  RecordData _existing(DocumentSnapshot<RecordData> snap, String message) =>
      snap.data() ?? (throw VertexException(message));

  Future<void> _changeCalendars(
    Transaction tx,
    String id,
    RecordData? previous,
    RecordData current,
  ) async {
    final oldKey = previous?['calendar'] as String?;
    final newKey = current['status'] == 'confirmed'
        ? current['calendar'] as String
        : null;
    final calendars = <String, RecordData>{};
    for (final key in {?oldKey, ?newKey}) {
      final snapshot = await tx.get(_calendar(key));
      final slot = key == oldKey ? previous! : current;
      final stored = snapshot.data();
      final String base;
      try {
        base = stored == null ? emptyLedger : readLedger(stored['mask']);
      } on FormatException {
        throw const VertexException(
          'The saved calendar is invalid. Try another date or contact support.',
        );
      }
      var mask = base;
      if (key == oldKey) {
        mask = changeLedger(
          mask,
          previous!,
          previous['kind'] == 'block' ? '2' : '1',
          '0',
        );
      }
      if (key == newKey) {
        mask = changeLedger(
          mask,
          current,
          '0',
          current['kind'] == 'block' ? '2' : '1',
        );
      }
      calendars[key] = {
        'day': slot['day'],
        'mask': mask,
        'bookingId': id,
        'changedAt': FieldValue.serverTimestamp(),
      };
    }
    for (final entry in calendars.entries) {
      tx.set(_calendar(entry.key), entry.value);
    }
  }

  void _writeEvent(Transaction tx, String id, RecordData record, String type) {
    final customer = record['customerId'];
    tx.set(_doc('bookingEvents', '${id}_${record['revision']}'), {
      'bookingId': id,
      'revision': record['revision'],
      'members': [customer, record['ownerId']],
      'customerId': customer,
      'fieldName': record['fieldName'],
      'start': record['start'],
      'type': type,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Reservation> _book(String fieldId, Slot slot) async {
    final user = _require(Role.player);
    final ref = db.collection('bookings').doc();
    await db.runTransaction((tx) async {
      final field = _existing(
        await tx.get(_doc('fields', fieldId)),
        'Field unavailable.',
      );
      final facility = _existing(
        await tx.get(_doc('facilities', field['facilityId'] as String)),
        'Facility unavailable.',
      );
      final customer = _existing(
        await tx.get(_ownProfile(user.id)),
        'Account unavailable.',
      );
      final listing = readField(fieldId, field);
      final price = listing.price;
      if (price == null || !matchesSchedule(listing, slot)) {
        throw const VertexException(
          'Choose consecutive times within the field schedule.',
        );
      }
      final slotMinutes = listing.schedule!.minutes;
      final count = slot.end.difference(slot.start).inMinutes ~/ slotMinutes;
      final record = <String, dynamic>{
        ...slotCoordinates(fieldId, slot),
        'kind': 'booking',
        'status': 'confirmed',
        'fieldId': fieldId,
        'ownerId': field['ownerId'],
        'customerId': user.id,
        'fieldName': field['name'],
        'sport': listing.sport.name,
        'format': listing.format,
        'price': price * count,
        if (count > 1) 'slotMinutes': slotMinutes,
        if (count > 1) 'unitPrice': price,
        'deposit': field['deposit'],
        'location':
            "${facility['district']}, ${facility['governorate']} · ${facility['address']}",
        'customerName': customer['name'],
        'customerEmail': customer['email'],
        'customerPhone': customer['phone'] ?? '',
        'confirmedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'revision': 0,
        'rated': false,
      };
      await _changeCalendars(tx, ref.id, null, record);
      tx.set(ref, record);
      _writeEvent(tx, ref.id, record, 'confirmed');
    });
    return _savedBooking(ref);
  }

  Future<Reservation> _savedBooking(DocumentReference<RecordData> ref) async {
    try {
      return readBooking(
        ref.id,
        _existing(
          await ref.get(),
          'Reservation saved. Reopen My bookings to check its status.',
        ),
      );
    } on FirebaseException {
      throw const VertexException(
        'The reservation was saved. Reopen My bookings to check its status.',
      );
    }
  }

  Future<Reservation> _reschedule(String id, Slot slot) async {
    final user = _require(Role.player);
    final ref = _booking(id);
    await db.runTransaction((tx) async {
      final previous = _existing(await tx.get(ref), 'Reservation unavailable.');
      if (previous['customerId'] != user.id ||
          previous['status'] != 'confirmed' ||
          !fromTimestamp(previous['start'])
              .isAfter(now.add(const Duration(hours: 24)))) {
        throw const VertexException(
          'Reschedule more than 24 hours before your original start time.',
        );
      }
      if (previous['kind'] != 'booking') {
        throw const VertexException('Reservation unavailable.');
      }
      final oldSlot = readSlot(previous);
      if (slot.end.difference(slot.start) !=
          oldSlot.end.difference(oldSlot.start)) {
        throw const VertexException('Keep the original reservation duration.');
      }
      final fieldId = previous['fieldId'] as String;
      final field = readField(
        fieldId,
        _existing(await tx.get(_doc('fields', fieldId)), 'Field unavailable.'),
      );
      if (!matchesSchedule(field, slot)) {
        throw const VertexException(
          'Choose consecutive times within the field schedule.',
        );
      }
      if (oldSlot.matches(slot)) {
        throw const VertexException('Choose a different time.');
      }
      final current = {
        ...previous,
        ...slotCoordinates(previous['fieldId'] as String, slot),
        'updatedAt': FieldValue.serverTimestamp(),
        'revision': (previous['revision'] as int) + 1,
      };
      await _changeCalendars(tx, id, previous, current);
      tx.set(ref, current);
      _writeEvent(tx, id, current, 'rescheduled');
    });
    return _savedBooking(ref);
  }

  Future<void> _cancel(String id, bool unpaid) async {
    final user = _require();
    final ref = _booking(id);
    var automaticBan = false;
    await db.runTransaction((tx) async {
      automaticBan = false;
      final previous = _existing(await tx.get(ref), 'Reservation unavailable.');
      if (previous['kind'] != 'booking' ||
          previous['status'] != 'confirmed' ||
          !fromTimestamp(previous['start']).isAfter(now)) {
        throw const VertexException(
          'Only upcoming reservations can be cancelled.',
        );
      }
      final owner = user.role == Role.owner && previous['ownerId'] == user.id;
      final player =
          user.role == Role.player && previous['customerId'] == user.id;
      if (!player && !owner) {
        throw const VertexException('Reservation unavailable.');
      }
      if (owner) {
        final deadline = readBooking(id, previous).deadline;
        if (!unpaid || deadline == null || !now.isAfter(deadline)) {
          throw const VertexException(
            'Confirm the deposit is unpaid after its agreed deadline.',
          );
        }
      }
      final late =
          player &&
          fromTimestamp(previous['start']).difference(now) <=
              const Duration(hours: 24);
      final current = {
        ...previous,
        'status': 'cancelled',
        'revision': (previous['revision'] as int) + 1,
        'updatedAt': FieldValue.serverTimestamp(),
        'late': late,
      };
      final profile = late
          ? _existing(
              await tx.get(_ownProfile(user.id)),
              'Account unavailable.',
            )
          : null;
      await _changeCalendars(tx, id, previous, current);
      tx.set(ref, current);
      if (profile != null) {
        final warnings = (profile['warnings'] as int) + 1;
        automaticBan = warnings >= 3;
        tx.update(_ownProfile(user.id), {
          'warnings': warnings,
          'banned': automaticBan,
          'lastWarning': id,
        });
      }
      _writeEvent(tx, id, current, late ? 'late' : 'cancelled');
    });
    if (automaticBan && _account?.id == user.id) _restrict(3);
  }

  Future<void> _block(String fieldId, Slot slot) async {
    final user = _require(Role.owner);
    final ref = db.collection('bookings').doc();
    await db.runTransaction((tx) async {
      final f = _existing(
        await tx.get(_doc('fields', fieldId)),
        'Field unavailable.',
      );
      if (f['ownerId'] != user.id) {
        throw const VertexException('Field unavailable.');
      }
      final record = <String, dynamic>{
        ...slotCoordinates(fieldId, slot),
        'fieldId': fieldId,
        'ownerId': user.id,
        'customerId': '',
        'kind': 'block',
        'status': 'confirmed',
        'revision': 0,
        'confirmedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await _changeCalendars(tx, ref.id, null, record);
      tx.set(ref, record);
    });
  }

  Future<void> _unblock(String fieldId, Slot slot) async {
    _require(Role.owner);
    final id = _bookingData.entries
        .where(
          (entry) =>
              entry.value['kind'] == 'block' &&
              entry.value['status'] == 'confirmed' &&
              entry.value['fieldId'] == fieldId &&
              readSlot(entry.value).matches(slot),
        )
        .firstOrNull
        ?.key;
    if (id == null) throw const VertexException('Blocked slot unavailable.');
    final ref = _booking(id);
    await db.runTransaction((tx) async {
      final previous = _existing(
        await tx.get(ref),
        'Blocked slot unavailable.',
      );
      if (previous['status'] != 'confirmed') {
        throw const VertexException('That slot is already unblocked.');
      }
      final current = {
        ...previous,
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
        'revision': (previous['revision'] as int) + 1,
      };
      await _changeCalendars(tx, id, previous, current);
      tx.set(ref, current);
    });
  }

  Future<void> _rate(String id, int stars, String comment) async {
    final user = _require(Role.player);
    final booking = _booking(id);
    await db.runTransaction((tx) async {
      final value = _existing(
        await tx.get(booking),
        'Reservation unavailable.',
      );
      if (stars < 1 ||
          stars > 5 ||
          value['customerId'] != user.id ||
          value['rated'] == true ||
          value['status'] != 'confirmed' ||
          fromTimestamp(value['end']).isAfter(now)) {
        throw const VertexException(
          'You can rate each completed reservation once.',
        );
      }
      final fieldId = value['fieldId'] as String;
      final field = _doc('fields', fieldId);
      final listing = _existing(await tx.get(field), 'Field unavailable.');
      tx.set(_doc('ratings', id), {
        'fieldId': fieldId,
        'stars': stars,
        'comment': comment.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.update(booking, {'rated': true});
      tx.update(field, {
        'ratingCount': (listing['ratingCount'] as int) + 1,
        'ratingSum': (listing['ratingSum'] as int) + stars,
        'lastRating': id,
      });
    });
  }
}
