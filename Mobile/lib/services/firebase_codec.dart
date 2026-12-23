import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/vertex_models.dart';
import '../utils/egypt_time.dart';

typedef RecordData = Map<String, dynamic>;

Sport readSport(Object? value) => switch ((value as String).toLowerCase()) {
  'football' => Sport.football,
  'padel' => Sport.padel,
  _ => throw const FormatException('Unknown sport'),
};

T? decodeRecord<T>(T Function() read, void Function(Object) onInvalid) {
  try {
    return read();
  } on Object catch (error) {
    onInvalid(error);
    return null;
  }
}

void validateCalendarReference(
  String bookingField,
  RecordData data,
  Slot slot,
) {
  final coordinates = slotCoordinates(bookingField, slot);
  if (coordinates['calendar'] != data['calendar'] ||
      coordinates['from'] != data['from'] ||
      coordinates['to'] != data['to'] ||
      (data['from'] as int) < 0 ||
      (data['to'] as int) > minutesPerLedger) {
    throw const FormatException('Invalid calendar reference');
  }
}

String readLedger(Object? value) {
  if (value is! String ||
      value.length != minutesPerLedger ||
      value.contains(RegExp('[^012]'))) {
    throw const FormatException('Invalid calendar mask');
  }
  return value;
}

String readBookingStatus(Object? value) => switch (value) {
  'cancelled' || 'confirmed' => value as String,
  _ => throw const FormatException('Unknown reservation status'),
};

String nonEmpty(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('Required text missing');
  }
  return value;
}

DateTime fromTimestamp(Object? value) => (value as Timestamp).toDate().toUtc();

Account readAccount(String id, RecordData data, {bool verified = true}) =>
    Account(
      id: id,
      name: nonEmpty(data['name']),
      email: data['email'] as String,
      phone: data['phone'] as String? ?? '',
      role: Role.values.byName(data['role'] as String),
      warnings: data['warnings'] as int,
      banned: data['banned'] as bool,
      verified: verified,
      restrictionReason: data['restrictionReason'] as String? ?? '',
      restrictedAt: data['restrictedAt'] is Timestamp
          ? (data['restrictedAt'] as Timestamp).toDate().toUtc()
          : null,
    );

ModerationEvent readModerationEvent(String id, RecordData data) =>
    ModerationEvent(
      id: id,
      targetType: switch (data['targetType']) {
        'user' || 'field' => data['targetType'] as String,
        _ => throw const FormatException('Unknown moderation target'),
      },
      targetId: nonEmpty(data['targetId']),
      recipientId: nonEmpty(data['recipientId']),
      action: switch (data['action']) {
        'ban' || 'unban' || 'removeField' || 'autoBan' =>
          data['action'] as String,
        _ => throw const FormatException('Unknown moderation action'),
      },
      reason: data['reason'] as String? ?? '',
      actorId: nonEmpty(data['actorId']),
      createdAt: fromTimestamp(data['createdAt']),
    );

Facility readFacility(String id, RecordData data) => Facility(
  id: id,
  ownerId: data['ownerId'] as String,
  name: nonEmpty(data['name']),
  governorate: data['governorate'] as String,
  district: data['district'] as String,
  address: data['address'] as String,
  latitude: data['latitude'] is num
      ? (data['latitude'] as num).toDouble()
      : double.nan,
  longitude: data['longitude'] is num
      ? (data['longitude'] as num).toDouble()
      : double.nan,
  sports: (data['sports'] as List).map((sport) => readSport(sport)).toSet(),
  amenities: List<String>.from(data['amenities'] as List),
);

RecordData writeFacility(Facility venue) => {
  'ownerId': venue.ownerId,
  'name': venue.name,
  'governorate': venue.governorate,
  'district': venue.district,
  'address': venue.address,
  'latitude': venue.latitude,
  'longitude': venue.longitude,
  'sports': venue.sports.map((sport) => sport.name).toList(),
  'amenities': venue.amenities,
};

Deposit? readDeposit(Object? input) {
  final data = input as RecordData?;
  if (data == null) return null;
  final amount = data['amount'] as num;
  final minutes = data['minutes'] as int;
  if (!amount.isFinite || amount <= 0 || minutes <= 0 || minutes > 525600) {
    throw const FormatException('Invalid deposit terms');
  }
  return Deposit(
    amount,
    nonEmpty(data['contact']),
    nonEmpty(data['instructions']),
    Duration(minutes: minutes),
  );
}

RecordData? writeDeposit(Deposit? value) => value == null
    ? null
    : {
        'amount': value.amount,
        'contact': value.contact,
        'instructions': value.instructions,
        'minutes': value.window.inMinutes,
      };

SportsField readField(String id, RecordData data) {
  final hours = data['hours'] as List;
  final sport = readSport(data['sport']);
  final minutes = data['minutes'] as int;
  final price = data['price'] as num?;
  if (hours.length != 7 ||
      minutes < 0 ||
      minutes > 1440 ||
      (price != null && (!price.isFinite || price <= 0))) {
    throw const FormatException('Invalid field price or schedule');
  }
  final weeklyHours = <int, DailyHours>{};
  for (var index = 0; index < hours.length; index++) {
    final entry = hours[index] as RecordData?;
    if (entry == null) continue;
    final start = entry['open'] as int;
    final end = entry['close'] as int;
    if (start < 0 ||
        end > 1440 ||
        start >= end ||
        minutes == 0 ||
        end - start < minutes) {
      throw const FormatException('Invalid opening hours');
    }
    weeklyHours[index + 1] = DailyHours(start, end);
  }
  return SportsField(
    id: id,
    facilityId: data['facilityId'] as String,
    name: nonEmpty(data['name']),
    sport: sport,
    format: sport == Sport.football ? data['format'] as int? : null,
    price: price,
    rules: data['rules'] as String,
    status: FieldStatus.values.byName(data['status'] as String),
    deposit: readDeposit(data['deposit']),
    schedule: minutes == 0 ? null : Schedule(weeklyHours, minutes),
    photos: (data['photos'] as List)
        .map((photo) {
          if (photo is Blob) return FieldPhoto.upload(photo.bytes);
          if (photo is String) return null;
          throw const FormatException('Invalid field photo');
        })
        .whereType<FieldPhoto>()
        .toList(),
    storedRatingCount: data['ratingCount'] as int,
    storedRatingSum: data['ratingSum'] as int,
  );
}

RecordData writeField(SportsField field) => {
  'facilityId': field.facilityId,
  'name': field.name,
  'sport': field.sport.name,
  'format': field.format,
  'price': field.price,
  'rules': field.rules,
  'deposit': writeDeposit(field.deposit),
  'minutes': field.schedule?.minutes ?? 0,
  'hours': [
    for (var day = 1; day <= 7; day++)
      if (field.schedule?.hours[day] case final hours?)
        {'open': hours.open, 'close': hours.close}
      else
        null,
  ],
  'photos': [
    for (final photo in field.photos)
      if (photo.bytes case final bytes?) Blob(bytes) else photo.asset!,
  ],
};

Slot readSlot(RecordData data) {
  final start = fromTimestamp(data['start']);
  final end = fromTimestamp(data['end']);
  if (!end.isAfter(start)) {
    throw const FormatException('Invalid reservation interval');
  }
  return Slot(start, end);
}

Reservation readBooking(String id, RecordData data) {
  final slot = readSlot(data);
  final sport = readSport(data['sport']);
  final minutes = data['slotMinutes'] as int?;
  final unit = data['unitPrice'] as num?;
  final price = data['price'] as num;
  final duration = slot.end.difference(slot.start).inMinutes;
  if (!price.isFinite ||
      price <= 0 ||
      (minutes == null) != (unit == null) ||
      (minutes != null &&
          (minutes <= 0 ||
              duration % minutes != 0 ||
              !unit!.isFinite ||
              unit <= 0 ||
              unit * (duration ~/ minutes) != price))) {
    throw const FormatException('Invalid reservation price or duration');
  }
  return Reservation(
    id: id,
    customerId: nonEmpty(data['customerId']),
    ownerId: nonEmpty(data['ownerId']),
    fieldId: nonEmpty(data['fieldId']),
    fieldName: nonEmpty(data['fieldName']),
    location: nonEmpty(data['location']),
    sport: sport,
    format: sport == Sport.football ? data['format'] as int? : null,
    slot: slot,
    price: price,
    deposit: readDeposit(data['deposit']),
    confirmedAt: fromTimestamp(data['confirmedAt']),
    cancelled: readBookingStatus(data['status']) == 'cancelled',
    slotMinutes: minutes,
    unitPrice: unit,
  );
}

const minutesPerLedger = 1500;
final emptyLedger = '0' * minutesPerLedger;

String calendarId(String fieldId, DateTime day) =>
    '${fieldId}_${day.millisecondsSinceEpoch}';

RecordData slotCoordinates(String fieldId, Slot slot) {
  final day = cairoDay(inCairo(slot.start));
  final baseline = day.subtract(const Duration(hours: 3));
  return {
    'start': Timestamp.fromDate(slot.start),
    'end': Timestamp.fromDate(slot.end),
    'day': Timestamp.fromDate(day),
    'calendar': calendarId(fieldId, day),
    'from': slot.start.difference(baseline).inMinutes,
    'to': slot.end.difference(baseline).inMinutes,
  };
}

String changeLedger(
  String mask,
  RecordData coordinates,
  String expected,
  String replacement,
) {
  final start = coordinates['from'] as int;
  final end = coordinates['to'] as int;
  if (start < 0 ||
      end > minutesPerLedger ||
      start >= end ||
      mask.substring(start, end) != expected * (end - start)) {
    throw const VertexException('That time is no longer available.');
  }
  return mask.replaceRange(start, end, replacement * (end - start));
}

Iterable<Slot> regularSlots(SportsField field, DateTime day) sync* {
  final schedule = field.schedule;
  final hours = schedule?.hours[day.weekday];
  if (hours == null || schedule == null || schedule.minutes <= 0) return;
  for (
    var minute = hours.open;
    minute + schedule.minutes <= hours.close;
    minute += schedule.minutes
  ) {
    final start = atMinute(day, minute);
    final end = atMinute(day, minute + schedule.minutes);
    if (start != null &&
        end != null &&
        end.difference(start).inMinutes == schedule.minutes) {
      yield Slot(start, end);
    }
  }
}

bool matchesSchedule(SportsField field, Slot interval) {
  final day = cairoDay(inCairo(interval.start));
  return consecutiveIntervals(
    regularSlots(field, day),
    interval.start,
  ).any(interval.matches);
}
