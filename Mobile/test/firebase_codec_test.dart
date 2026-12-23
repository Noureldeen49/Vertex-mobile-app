import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vertex/models/vertex_models.dart';
import 'package:vertex/services/firebase_codec.dart';
import 'package:vertex/utils/egypt_time.dart';

RecordData field(Object sport, {List<Object> photos = const []}) => {
  'facilityId': 'venue',
  'name': 'Pitch',
  'price': 575,
  'sport': sport,
  'status': 'active',
  'format': 5,
  'rules': '',
  'minutes': 90,
  'hours': [
    {'open': 0, 'close': 360},
    null,
    null,
    null,
    null,
    null,
    null,
  ],
  'ratingCount': 0,
  'ratingSum': 0,
  'photos': photos,
};

void main() {
  test('live snapshot replacements isolate malformed documents and restore corrected documents', () {
    final errors = <Object>[];
    List<SportsField> decode(RecordData update) => [
      for (final record in [field('football'), update])
        ?decodeRecord(() => readField('pitch', record), errors.add),
    ];
    expect(decode(field('Padel')).map((item) => item.sport), [
      Sport.football,
      Sport.padel,
    ]);
    expect(decode(field('Padel')).last.format, isNull);
    expect(decode(field('unknown')).length, 1);
    expect(decode(field(999)).length, 1);
    expect(decode(field('padel')..['status'] = 'Active').length, 1);
    expect(decode(field('padel')..['hours'] = {}).length, 1);
    expect(errors, hasLength(4));
    final corrected = decode(field('PADel')).last;
    expect(writeField(corrected)['sport'], 'padel');
  });

  test('authorization values and calendar masks fail closed', () {
    final profile = <String, dynamic>{
      'name': 'Name',
      'email': 'name@example.test',
      'role': 'player',
      'warnings': 0,
      'banned': false,
    };
    expect(readAccount('legacy', profile).phone, '');
    expect(
      () => readAccount('invalid', {...profile, 'role': 'Admin'}),
      throwsArgumentError,
    );
    expect(
      () => readAccount('invalid', {...profile, 'banned': 'false'}),
      throwsA(isA<TypeError>()),
    );
    expect(() => readBookingStatus('Confirmed'), throwsFormatException);
    expect(() => readLedger('0'), throwsFormatException);
    expect(readLedger(emptyLedger), emptyLedger);
  });

  test('stock references are placeholders and uploads stay attached to their own field', () {
    final bytes = Uint8List.fromList([1, 2, 3]);
    final first = readField('one', field('football', photos: [Blob(bytes)]));
    final second = readField(
      'two',
      field('padel', photos: ['assets/venues/district.jpg']),
    );
    final replacement = readField(
      'one',
      field(
        'football',
        photos: [
          Blob(Uint8List.fromList([4, 5, 6])),
        ],
      ),
    );
    expect(first.photos.single.bytes, bytes);
    expect(second.photos, isEmpty);
    expect(replacement.photos.single.bytes, [4, 5, 6]);
  });

  test(
    'only ungapped multiples of the configured slot can form an interval',
    () {
      final day = DateTime.utc(2030, 1, 7);
      final venue = readField('one', field('football'));
      final slots = regularSlots(venue, day).toList();
      final start = slots.first.start;
      expect(
        consecutiveIntervals(slots, start).last.end.difference(start).inMinutes,
        360,
      );
      expect(consecutiveIntervals([slots.first, slots.last], start).length, 1);
      expect(
        matchesSchedule(
          venue,
          Slot(start, start.add(const Duration(minutes: 180))),
        ),
        isTrue,
      );
      expect(
        matchesSchedule(
          venue,
          Slot(start, start.add(const Duration(minutes: 120))),
        ),
        isFalse,
      );
    },
  );

  test(
    'canonical phone validation accepts Egyptian and international input',
    () {
      expect(normalizedPhone('011 1234 5678'), '+201112345678');
      expect(normalizedPhone('00201212345678'), '+201212345678');
      expect(
        normalizedPhone(
          '\u0660\u0661\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668',
        ),
        '+201012345678',
      );
      expect(normalizedPhone('+44 20 7946 0958'), '+442079460958');
      expect(normalizedPhone('01912345678'), isNull);
      expect(normalizedPhone('+201912345678'), isNull);
      expect(normalizedPhone(''), isNull);
    },
  );

  test('directions retain the saved latitude then longitude and reject invalid locations', () {
    Facility venue(double latitude, double longitude) => Facility(
      id: 'cairo-tower',
      ownerId: 'owner',
      name: 'Cairo Tower',
      governorate: 'Cairo',
      district: 'Zamalek',
      address: 'Cairo Tower',
      latitude: latitude,
      longitude: longitude,
      sports: {},
      amenities: [],
    );
    expect(
      venue(30.0459, 31.2243).directions?.queryParameters['destination'],
      '30.0459,31.2243',
    );
    expect(venue(100, 31).directions, isNull);
    expect(venue(0, 0).directions, isNull);
  });

  test('moderation fields and events decode safely and reject invalid actions', () {
    final when = Timestamp.fromDate(DateTime.utc(2026, 12, 23, 12));
    final restricted = readAccount('u1', {
      'name': 'Player',
      'email': 'p@example.test',
      'role': 'player',
      'warnings': 2,
      'banned': true,
      'restrictionReason': 'Repeated misconduct',
      'restrictedAt': when,
    });
    expect(restricted.restrictionReason, 'Repeated misconduct');
    expect(restricted.restrictedAt, DateTime.utc(2026, 12, 23, 12));

    final event = readModerationEvent('m1', {
      'targetType': 'field',
      'targetId': 'f4',
      'recipientId': 'o2',
      'action': 'removeField',
      'reason': 'Rating below 2.0 across 10 reviews.',
      'actorId': 'a1',
      'createdAt': when,
    });
    expect(event.actionLabel, 'Field removed');
    expect(event.recipientId, 'o2');

    expect(
      () => readModerationEvent('m2', {
        'targetType': 'field',
        'targetId': 'f4',
        'recipientId': 'o2',
        'action': 'suspendField',
        'reason': 'Unsupported action.',
        'actorId': 'a1',
        'createdAt': when,
      }),
      throwsFormatException,
    );
  });
}
