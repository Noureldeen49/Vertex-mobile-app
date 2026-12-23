import 'dart:typed_data';

enum Role {
  player('Player'),
  owner('Field owner'),
  admin('Administrator');

  const Role(this.label);
  final String label;
}

enum Sport {
  football('Football'),
  padel('Padel');

  const Sport(this.label);
  final String label;
}

enum FieldStatus { active, inactive, removed }

enum BookingStatus { upcoming, inProgress, completed, cancelled }

class VertexException implements Exception {
  const VertexException(this.message);
  final String message;
}

class Account {
  const Account({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.warnings = 0,
    this.banned = false,
    this.verified = false,
    this.restrictionReason = '',
    this.restrictedAt,
  });
  final String id, name, email, phone, restrictionReason;
  final Role role;
  final int warnings;
  final bool banned, verified;
  final DateTime? restrictedAt;

  Account copyWith({
    String? name,
    String? phone,
    int? warnings,
    bool? banned,
    bool? verified,
    String? restrictionReason,
    DateTime? restrictedAt,
    bool clearRestrictedAt = false,
  }) => Account(
    id: id,
    name: name ?? this.name,
    email: email,
    role: role,
    phone: phone ?? this.phone,
    warnings: warnings ?? this.warnings,
    banned: banned ?? this.banned,
    verified: verified ?? this.verified,
    restrictionReason: restrictionReason ?? this.restrictionReason,
    restrictedAt: clearRestrictedAt
        ? null
        : (restrictedAt ?? this.restrictedAt),
  );
}

bool validCoordinates(double latitude, double longitude) =>
    latitude.isFinite &&
    longitude.isFinite &&
    latitude.abs() <= 90 &&
    longitude.abs() <= 180 &&
    (latitude != 0 || longitude != 0);

class Facility {
  Facility({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.governorate,
    required this.district,
    required this.address,
    required this.latitude,
    required this.longitude,
    required Set<Sport> sports,
    required List<String> amenities,
  }) : sports = Set.unmodifiable(sports),
       amenities = List.unmodifiable(amenities);
  final String id, ownerId, name, governorate, district, address;
  final double latitude, longitude;
  final Set<Sport> sports;
  final List<String> amenities;
  String get location => '$district, $governorate';
  bool get hasLocation => validCoordinates(latitude, longitude);
  Uri? get directions => !hasLocation
      ? null
      : Uri.https('www.google.com', '/maps/dir/', {
          'api': '1',
          'destination': '$latitude,$longitude',
        });
}

class Deposit {
  const Deposit(this.amount, this.contact, this.instructions, this.window);
  final num amount;
  final String contact, instructions;
  final Duration window;
}

class DailyHours {
  const DailyHours(this.open, this.close);
  final int open, close;
}

class Schedule {
  Schedule(Map<int, DailyHours> hours, this.minutes)
    : hours = Map.unmodifiable(hours);
  final Map<int, DailyHours> hours;
  final int minutes;
}

class FieldPhoto {
  const FieldPhoto.asset(String path) : asset = path, bytes = null;
  FieldPhoto.upload(this.bytes) : asset = null;
  final String? asset;
  final Uint8List? bytes;
}

class SportsField {
  SportsField({
    required this.id,
    required this.facilityId,
    required this.name,
    required this.sport,
    this.format,
    this.price,
    this.schedule,
    this.deposit,
    this.rules = '',
    List<FieldPhoto> photos = const [],
    this.status = FieldStatus.active,
    this.storedRatingCount,
    this.storedRatingSum,
  }) : photos = List.unmodifiable(photos);
  final String id, facilityId, name, rules;
  final Sport sport;
  final int? format;
  final num? price;
  final Schedule? schedule;
  final Deposit? deposit;
  final List<FieldPhoto> photos;
  final FieldStatus status;
  final int? storedRatingCount, storedRatingSum;
  String get type => sport != Sport.football || format == null
      ? sport.label
      : '$format-a-side';

  SportsField withStatus(FieldStatus value) => SportsField(
    id: id,
    facilityId: facilityId,
    name: name,
    sport: sport,
    format: format,
    price: price,
    schedule: schedule,
    deposit: deposit,
    rules: rules,
    photos: photos,
    status: value,
    storedRatingCount: storedRatingCount,
    storedRatingSum: storedRatingSum,
  );
}

class Slot {
  const Slot(this.start, this.end);
  final DateTime start, end;
  bool overlaps(Slot other) =>
      start.isBefore(other.end) && end.isAfter(other.start);
  bool matches(Slot other) =>
      start.isAtSameMomentAs(other.start) && end.isAtSameMomentAs(other.end);
}

Iterable<Slot> consecutiveIntervals(
  Iterable<Slot> slots,
  DateTime start,
) sync* {
  var end = start;
  for (final slot in slots) {
    if (slot.start.isBefore(end)) continue;
    if (!slot.start.isAtSameMomentAs(end)) break;
    end = slot.end;
    yield Slot(start, end);
  }
}

class Reservation {
  const Reservation({
    required this.id,
    required this.customerId,
    required this.ownerId,
    required this.fieldId,
    required this.fieldName,
    required this.location,
    required this.sport,
    this.format,
    required this.slot,
    required this.price,
    this.unitPrice,
    this.slotMinutes,
    required this.confirmedAt,
    this.deposit,
    this.cancelled = false,
  });
  final String id, customerId, ownerId, fieldId, fieldName, location;
  final Sport sport;
  final int? format;
  final Slot slot;
  final num price;
  final num? unitPrice;
  final int? slotMinutes;
  Duration get duration => slot.end.difference(slot.start);
  int get slotCount =>
      slotMinutes == null ? 1 : duration.inMinutes ~/ slotMinutes!;

  final DateTime confirmedAt;
  final Deposit? deposit;
  final bool cancelled;
  DateTime? get deadline =>
      deposit == null ? null : confirmedAt.add(deposit!.window);
  BookingStatus status(DateTime now) {
    if (cancelled) return BookingStatus.cancelled;
    if (!now.isBefore(slot.end)) return BookingStatus.completed;
    if (!now.isBefore(slot.start)) return BookingStatus.inProgress;
    return BookingStatus.upcoming;
  }

  Reservation copyWith({Slot? slot, bool? cancelled}) => Reservation(
    id: id,
    customerId: customerId,
    ownerId: ownerId,
    fieldId: fieldId,
    fieldName: fieldName,
    location: location,
    sport: sport,
    format: format,
    slot: slot ?? this.slot,
    price: price,
    unitPrice: unitPrice,
    slotMinutes: slotMinutes,
    confirmedAt: confirmedAt,
    deposit: deposit,
    cancelled: cancelled ?? this.cancelled,
  );
}

class Rating {
  const Rating(
    this.reservationId,
    this.fieldId,
    this.stars, [
    this.comment = '',
  ]);
  final String reservationId, fieldId, comment;
  final int stars;
}

class VertexNotice {
  VertexNotice(this.id, this.title, this.body, this.createdAt);
  final String id, title, body;
  final DateTime createdAt;
  bool read = false;
}

class ModerationEvent {
  const ModerationEvent({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.recipientId,
    required this.action,
    required this.reason,
    required this.actorId,
    required this.createdAt,
  });
  final String id, targetType, targetId, recipientId, action, reason, actorId;
  final DateTime createdAt;

  String get actionLabel => switch (action) {
    'ban' => 'Account restricted',
    'autoBan' => 'Automatic restriction',
    'unban' => 'Account restored',
    'removeField' => 'Field removed',
    _ => 'Moderation action',
  };
}

class FieldFilter {
  const FieldFilter({
    this.query = '',
    this.sport,
    this.governorate = '',
    this.district = '',
    this.maxPrice,
    this.date,
    this.minute,
    this.format,
  });
  final String query, governorate, district;
  final Sport? sport;
  final num? maxPrice;
  final int? minute, format;
  final DateTime? date;
}
