import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'package:vertex/models/vertex_models.dart';
import 'package:vertex/utils/egypt_time.dart';

import 'demo_data.dart';

import 'package:vertex/services/vertex_repository.dart';

class DemoRepository extends ChangeNotifier
    implements VertexRepository, VertexDemoSession {
  DemoRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    for (final user in demoAccounts) {
      _users[user.id] = user;
      _savePassword(user.id, demoPassword);
    }
    _facilities.addEntries(demoFacilities().map((f) => MapEntry(f.id, f)));
    _fields.addEntries(demoFields().map((f) => MapEntry(f.id, f)));

    for (var index = 0; index < 10; index++) {
      _seedRating('f1', index, index == 9 ? 4 : 5);
      _seedRating('f2', index, index < 8 ? 5 : 4);
      _seedRating('f4', index, index < 7 ? 1 : 2);
    }
    _seedRating('f3', 0, 5);
    final past = now.subtract(const Duration(days: 2));
    _bookings['VX-1001'] = _snapshot(
      field('f1'),
      'VX-1001',
      'p1',
      Slot(past, past.add(const Duration(hours: 1))),
      past.subtract(const Duration(days: 2)),
    );
    final future = atMinute(cairoDay(inCairo(now), 2), 1080)!;
    _bookings['VX-1002'] = _snapshot(
      field('f2'),
      'VX-1002',
      'p1',
      Slot(future, future.add(const Duration(hours: 1))),
      now.subtract(const Duration(hours: 3)),
    );
  }

  final DateTime Function() _clock;
  final _users = <String, Account>{};
  final _passwords = <String, (String, Digest)>{};
  final _resets = <String, DateTime>{};
  final _facilities = <String, Facility>{};
  final _fields = <String, SportsField>{};
  final _bookings = <String, Reservation>{};
  final _ratings = <String, Rating>{};
  final _favorites = <String, Set<String>>{};
  final _blocks = <String, List<Slot>>{};
  final _inbox = <String, List<VertexNotice>>{};
  String? _current;
  String? _sessionMessage;
  int _sequence = 2000;
  String _id(String prefix) => '$prefix${++_sequence}';
  @override
  DateTime get now => _clock().toUtc();
  @override
  Account? get account => _users[_current];
  @override
  String? get sessionMessage => _sessionMessage;

  Never _fail(String message) => throw VertexException(message);

  void _seedRating(String fieldId, int index, int stars) {
    final id = 'sample-$fieldId-$index';
    final begin = now.subtract(Duration(days: 12 + index));
    _bookings[id] = _snapshot(
      field(fieldId),
      id,
      'p2',
      Slot(begin, begin.add(const Duration(hours: 1))),
      begin.subtract(const Duration(days: 2)),
    );
    _ratings[id] = Rating(id, fieldId, stars);
  }

  Account _require([Role? role]) {
    final user = account;
    if (user == null ||
        user.banned ||
        !user.verified ||
        (role != null && user.role != role)) {
      _fail('This action is unavailable for your account.');
    }
    return user;
  }

  Account? _byEmail(String email) {
    for (final user in _users.values) {
      if (user.email == normalizeEmail(email)) return user;
    }
    return null;
  }

  Digest _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password'));
  void _savePassword(String id, String password) {
    final random = Random.secure();
    final salt = List.generate(18, (_) => random.nextInt(256)).join('.');
    _passwords[id] = (salt, _hash(salt, password));
  }

  @override
  Future<void> openDemo(Role role) => login(demoEmails[role]!, demoPassword);

  @override
  Future<void> login(String email, String password) async {
    final user = _byEmail(email);
    final credentials = _passwords[user?.id];
    if (user == null ||
        credentials == null ||
        credentials.$2 != _hash(credentials.$1, password)) {
      _fail('Email or password is incorrect.');
    }
    if (user.banned) {
      final reason = user.restrictionReason.trim();
      _fail(
        reason.isNotEmpty
            ? 'This account is restricted. Reason: $reason'
            : 'This account is restricted.',
      );
    }
    _sessionMessage = null;
    _current = user.id;
    debugPrint('VERTEX demo session opened.');
    notifyListeners();
  }

  @override
  Future<void> register(
    String name,
    String email,
    String password,
    Role role,
    String phone,
  ) async {
    if (role == Role.admin) _fail('Admin accounts are provisioned internally.');
    if (_byEmail(email) != null) _fail('An account already uses this email.');
    if (name.trim().isEmpty ||
        emailError(email) != null ||
        passwordError(password) != null ||
        phoneError(phone) != null) {
      _fail('Check your registration details.');
    }
    final id = _id('user-');
    _users[id] = Account(
      id: id,
      name: name.trim(),
      email: normalizeEmail(email),
      phone: normalizedPhone(phone)!,
      role: role,
    );
    _savePassword(id, password);
    _sessionMessage = null;
    _current = id;
    notifyListeners();
  }

  @override
  Future<void> verifyEmail() async {
    final user = account;
    if (user == null || user.banned) _fail('Sign in to continue.');
    _users[user.id] = user.copyWith(verified: true);
    notifyListeners();
  }

  @override
  Future<ResetDelivery> requestReset(String email) async {
    final user = _byEmail(email);
    if (user != null) _resets[user.id] = now.add(const Duration(minutes: 30));
    return ResetDelivery.demoLink;
  }

  @override
  Future<void> resetPassword(String email, String password) async {
    final user = _byEmail(email);
    final deadline = _resets[user?.id];
    if (user == null || deadline == null || !now.isBefore(deadline)) {
      _fail('The demo link is invalid or has expired.');
    }
    if (passwordError(password) != null) _fail('Use at least 8 characters.');
    _savePassword(user.id, password);
    _resets.remove(user.id);
  }

  @override
  void logout() {
    _current = null;
    _sessionMessage = null;
    notifyListeners();
  }

  @override
  void updateProfile(String name, String phone) {
    final user = _require();
    if (name.trim().isEmpty) _fail('Enter your name.');
    _users[user.id] = user.copyWith(
      name: name.trim(),
      phone: normalizedPhone(phone) ?? _fail('Enter a valid phone number.'),
    );
    notifyListeners();
  }

  @override
  SportsField field(String id) => _fields[id] ?? _fail('Field unavailable.');
  @override
  Facility facility(String id) =>
      _facilities[id] ?? _fail('Facility unavailable.');
  Account _owner(SportsField f) => _users[facility(f.facilityId).ownerId]!;
  bool _visible(SportsField f) =>
      f.status == FieldStatus.active && !_owner(f).banned;
  bool _configured(SportsField f) =>
      f.price != null && f.schedule != null && f.schedule!.hours.isNotEmpty;

  @override
  List<SportsField> discover(FieldFilter filter) {
    _require(Role.player);
    return _fields.values.where((f) {
      final venue = facility(f.facilityId);
      if (!_visible(f) ||
          !f.name.toLowerCase().contains(filter.query.trim().toLowerCase())) {
        return false;
      }
      if (filter.sport != null && f.sport != filter.sport) return false;
      if (!venue.governorate.toLowerCase().contains(
        filter.governorate.trim().toLowerCase(),
      )) {
        return false;
      }
      if (!venue.district.toLowerCase().contains(
        filter.district.trim().toLowerCase(),
      )) {
        return false;
      }
      if (filter.maxPrice != null &&
          (f.price == null || f.price! > filter.maxPrice!)) {
        return false;
      }
      if (filter.format != null && f.format != filter.format) return false;
      if (filter.date != null) {
        return slots(f.id, filter.date!).any((s) {
          final local = inCairo(s.start);
          return filter.minute == null ||
              local.hour * 60 + local.minute == filter.minute;
        });
      }
      return true;
    }).toList();
  }

  @override
  List<SportsField> get favorites {
    final user = _require(Role.player);
    return [
      for (final id in _favorites[user.id] ?? <String>{})
        if (_visible(field(id))) field(id),
    ];
  }

  @override
  bool isFavorite(String fieldId) =>
      _favorites[_require(Role.player).id]?.contains(fieldId) ?? false;

  @override
  void toggleFavorite(String fieldId) {
    final user = _require(Role.player);
    if (!_visible(field(fieldId))) _fail('Field unavailable.');
    final saved = _favorites.putIfAbsent(user.id, () => {});
    if (!saved.add(fieldId)) saved.remove(fieldId);
    notifyListeners();
  }

  @override
  List<Rating> ratings(String fieldId) =>
      _ratings.values.where((r) => r.fieldId == fieldId).toList();

  Iterable<Slot> _regular(SportsField field, DateTime day) sync* {
    final schedule = field.schedule;
    final hours = schedule?.hours[day.weekday];
    if (hours == null || schedule == null) return;
    var minute = hours.open;
    while (minute < hours.close) {
      final next = minute + schedule.minutes;
      if (next > hours.close) break;
      final start = atMinute(day, minute);
      minute = next;
      final end = atMinute(day, minute);
      // Skip discontinuities in the local clock during a daylight-saving change.
      if (start == null ||
          end == null ||
          end.difference(start).inMinutes != schedule.minutes) {
        continue;
      }
      yield Slot(start, end);
    }
  }

  bool _occupied(String fieldId, Slot slot, String? moving) {
    for (final booking in _bookings.values) {
      if (booking.id == moving ||
          booking.cancelled ||
          booking.fieldId != fieldId) {
        continue;
      }
      if (booking.slot.overlaps(slot)) return true;
    }
    return false;
  }

  @override
  List<Slot> slots(String fieldId, DateTime day, {String? moving}) {
    final user = _require();
    final f = field(fieldId);
    final asOf = now;
    final original = _bookings[moving];
    if (moving != null &&
        (original == null ||
            user.role != Role.player ||
            original.customerId != user.id ||
            original.fieldId != fieldId ||
            original.cancelled ||
            original.slot.start.difference(asOf) <=
                const Duration(hours: 24))) {
      return [];
    }
    return _availableSlots(user, f, day, asOf, original);
  }

  List<Slot> _availableSlots(
    Account user,
    SportsField f,
    DateTime day,
    DateTime asOf,
    Reservation? original,
  ) {
    if (user.role == Role.player && (!_visible(f) || !_configured(f))) {
      return [];
    }
    if (user.role == Role.owner && _owner(f).id != user.id) {
      _fail('This field belongs to another owner.');
    }
    final depositDeadline = original == null
        ? (f.deposit == null ? null : asOf.add(f.deposit!.window))
        : original.deadline;
    final result = <Slot>[];
    for (final s in _regular(f, day)) {
      if (!s.start.isAfter(asOf) || _occupied(f.id, s, original?.id)) continue;
      if (blocked(f.id).any(s.overlaps)) continue;
      if (user.role == Role.player &&
          depositDeadline != null &&
          !s.start.isAfter(depositDeadline)) {
        continue;
      }
      result.add(s);
    }
    return result;
  }

  @override
  List<Slot> blocked(String fieldId) =>
      List.unmodifiable(_blocks[fieldId] ?? const []);

  @override
  List<Reservation> get reservations {
    final user = _require();
    final result = _bookings.values
        .where(
          (b) => user.role == Role.player
              ? b.customerId == user.id
              : b.ownerId == user.id,
        )
        .toList();
    return result..sort((a, b) => b.slot.start.compareTo(a.slot.start));
  }

  @override
  Account customerFor(Reservation reservation) {
    final owner = _require(Role.owner);
    final booking = _bookings[reservation.id];
    if (booking == null || booking.ownerId != owner.id) {
      _fail('Reservation unavailable.');
    }
    return _users[booking.customerId]!;
  }

  Reservation _snapshot(
    SportsField f,
    String id,
    String customer,
    Slot slot,
    DateTime confirmedAt,
  ) => Reservation(
    id: id,
    customerId: customer,
    ownerId: _owner(f).id,
    fieldId: f.id,
    fieldName: f.name,
    location: [
      facility(f.facilityId).location,
      facility(f.facilityId).address,
    ].join(' · '),
    sport: f.sport,
    format: f.format,
    slot: slot,
    price:
        f.price! *
        (slot.end.difference(slot.start).inMinutes ~/ f.schedule!.minutes),
    slotMinutes: f.schedule!.minutes,
    unitPrice: f.price!,
    deposit: f.deposit,
    confirmedAt: confirmedAt,
  );

  void _checkSlot(
    Account user,
    SportsField f,
    Slot s,
    DateTime asOf, {
    Reservation? original,
  }) {
    if (!_visible(f) || !_configured(f)) {
      _fail('This field is no longer bookable.');
    }
    final available = _availableSlots(
      user,
      f,
      cairoDay(inCairo(s.start)),
      asOf,
      original,
    );
    if (!consecutiveIntervals(available, s.start).any(s.matches)) {
      _fail('That slot is no longer available. Select another time.');
    }
  }

  @override
  Future<Reservation> book(String fieldId, Slot slot) async {
    final user = _require(Role.player);
    final f = field(fieldId);
    final confirmedAt = now;
    _checkSlot(user, f, slot, confirmedAt);
    final result = _snapshot(f, _id('VX-'), user.id, slot, confirmedAt);
    _bookings[result.id] = result;
    _announce(result, 'Reservation confirmed');
    notifyListeners();
    return result;
  }

  @override
  Future<Reservation> reschedule(String id, Slot slot) async {
    final user = _require(Role.player);
    final b = _bookings[id];
    if (b == null || b.customerId != user.id || b.cancelled) {
      _fail('Reservation unavailable.');
    }
    final asOf = now;
    if (b.slot.start.difference(asOf) <= const Duration(hours: 24)) {
      _fail('Reschedule more than 24 hours before your original start time.');
    }
    if (b.duration != slot.end.difference(slot.start)) {
      _fail('Keep the original reservation duration.');
    }
    if (b.slot.matches(slot)) _fail('Choose a different time.');
    _checkSlot(user, field(b.fieldId), slot, asOf, original: b);
    final updated = b.copyWith(slot: slot);
    _bookings[id] = updated;
    _announce(updated, 'Reservation rescheduled');
    notifyListeners();
    return updated;
  }

  @override
  void cancel(String id, {bool unpaidOutsideVertex = false}) {
    final user = _require();
    final b = _bookings[id];
    final asOf = now;
    if (b == null || b.status(asOf) != BookingStatus.upcoming) {
      _fail('Only upcoming reservations can be cancelled.');
    }
    final player = user.role == Role.player && b.customerId == user.id;
    final owner = user.role == Role.owner && b.ownerId == user.id;
    if (!player && !owner) _fail('Reservation unavailable.');
    if (owner &&
        (!unpaidOutsideVertex ||
            b.deadline == null ||
            !asOf.isAfter(b.deadline!))) {
      _fail('Confirm the deposit is unpaid after the deposit deadline.');
    }
    _bookings[id] = b.copyWith(cancelled: true);
    _announce(b, 'Reservation cancelled');
    if (player && b.slot.start.difference(asOf) <= const Duration(hours: 24)) {
      final count = user.warnings + 1;
      _users[user.id] = user.copyWith(warnings: count);
      _notify(
        user.id,
        'Late cancellation warning',
        'Warning $count of 3. Late cancellation warnings can restrict your account.',
      );
      if (count >= 3) _ban(user.id, true, automatic: true);
    }
    notifyListeners();
  }

  @override
  bool hasRating(String reservationId) => _ratings.containsKey(reservationId);

  @override
  void rate(String reservationId, int stars, String comment) {
    final user = _require(Role.player);
    final b = _bookings[reservationId];
    if (b == null ||
        b.customerId != user.id ||
        b.status(now) != BookingStatus.completed ||
        hasRating(reservationId) ||
        stars < 1 ||
        stars > 5) {
      _fail('You can rate each completed reservation once.');
    }
    _ratings[reservationId] = Rating(
      reservationId,
      b.fieldId,
      stars,
      comment.trim(),
    );
    notifyListeners();
  }

  void _notify(String user, String title, String body) => _inbox
      .putIfAbsent(user, () => [])
      .insert(0, VertexNotice(_id('notice-'), title, body, now));

  void _announce(Reservation b, String title) {
    final body =
        '${b.fieldName} · ${dateLabel(b.slot.start)}, ${timeLabel(b.slot.start)} · ${b.id}';
    _notify(b.customerId, title, body);
    _notify(b.ownerId, title, body);
  }

  @override
  List<VertexNotice> get notices =>
      List.unmodifiable(_inbox[_require().id] ?? const []);

  @override
  void markRead() {
    for (final notice in notices) {
      notice.read = true;
    }
    notifyListeners();
  }

  @override
  List<Facility> get ownedFacilities {
    final owner = _require(Role.owner);
    return _facilities.values.where((v) => v.ownerId == owner.id).toList();
  }

  @override
  List<SportsField> get ownedFields {
    final owner = _require(Role.owner);
    return _fields.values.where((f) => _owner(f).id == owner.id).toList();
  }

  @override
  void saveFacility(Facility value) {
    final owner = _require(Role.owner);
    final previous = _facilities[value.id];
    if (previous != null && previous.ownerId != owner.id ||
        value.ownerId != owner.id) {
      _fail('Facility unavailable.');
    }
    if ([
          value.name,
          value.governorate,
          value.district,
          value.address,
        ].any((s) => s.trim().isEmpty) ||
        !value.latitude.isFinite ||
        !value.longitude.isFinite ||
        value.latitude.abs() > 90 ||
        value.longitude.abs() > 180 ||
        value.sports.isEmpty) {
      _fail('Check your facility details.');
    }
    if (ownedFields.any(
      (f) =>
          f.facilityId == value.id &&
          f.status != FieldStatus.removed &&
          !value.sports.contains(f.sport),
    )) {
      _fail('Keep the sports assigned to your existing fields.');
    }
    final id = previous == null ? _id('facility-') : value.id;
    _facilities[id] = Facility(
      id: id,
      ownerId: owner.id,
      name: value.name,
      governorate: value.governorate,
      district: value.district,
      address: value.address,
      latitude: value.latitude,
      longitude: value.longitude,
      sports: value.sports,
      amenities: value.amenities,
    );
    notifyListeners();
  }

  @override
  void saveField(SportsField value) {
    final owner = _require(Role.owner);
    final venue = facility(value.facilityId);
    final previous = _fields[value.id];
    if (venue.ownerId != owner.id ||
        previous != null &&
            (_owner(previous).id != owner.id ||
                previous.status == FieldStatus.removed ||
                previous.facilityId != venue.id)) {
      _fail('Field unavailable.');
    }
    if (value.name.trim().isEmpty || !venue.sports.contains(value.sport)) {
      _fail('Enter a name and select a supported sport.');
    }
    if (value.sport == Sport.football && ![5, 7, 11].contains(value.format)) {
      _fail('Select a football format.');
    }
    if (value.price case final price? when !price.isFinite || price <= 0) {
      _fail('Set a positive booking price.');
    }
    final schedule = value.schedule;
    if (schedule != null &&
        (schedule.minutes <= 0 ||
            schedule.hours.isEmpty ||
            schedule.hours.entries.any((entry) {
              final h = entry.value;
              return entry.key < 1 ||
                  entry.key > 7 ||
                  h.open < 0 ||
                  h.close > 1440 ||
                  h.close - h.open < schedule.minutes;
            }))) {
      _fail('Check your weekly hours and slot duration.');
    }
    final deposit = value.deposit;
    if (deposit != null &&
        (!deposit.amount.isFinite ||
            deposit.amount <= 0 ||
            deposit.window.inMinutes <= 0 ||
            deposit.contact.isEmpty ||
            deposit.instructions.isEmpty)) {
      _fail('Complete all deposit terms.');
    }
    final id = previous == null ? _id('field-') : value.id;
    _fields[id] = SportsField(
      id: id,
      facilityId: venue.id,
      name: value.name,
      sport: value.sport,
      format: value.format,
      price: value.price,
      schedule: schedule,
      deposit: deposit,
      rules: value.rules,
      photos: value.photos,
      status: previous?.status ?? FieldStatus.active,
    );
    notifyListeners();
  }

  SportsField _owned(String fieldId) {
    final user = _require(Role.owner);
    final f = field(fieldId);
    if (_owner(f).id != user.id || f.status == FieldStatus.removed) {
      _fail('Field unavailable.');
    }
    return f;
  }

  @override
  void setBlocked(String fieldId, Slot slot, bool blocked) {
    final f = _owned(fieldId);
    final list = _blocks.putIfAbsent(fieldId, () => []);
    if (blocked) {
      if (!slot.start.isAfter(now) ||
          !_regular(f, cairoDay(inCairo(slot.start))).any(slot.matches) ||
          _occupied(fieldId, slot, null) ||
          list.any(slot.overlaps)) {
        _fail('This slot cannot be blocked.');
      }
      list.add(slot);
    } else {
      list.removeWhere(slot.matches);
    }
    notifyListeners();
  }

  @override
  void deactivate(String fieldId) {
    final f = _owned(fieldId);
    _fields[f.id] = f.withStatus(FieldStatus.inactive);
    notifyListeners();
  }

  @override
  List<Account> get accounts {
    _require(Role.admin);
    return _users.values.toList();
  }

  @override
  List<SportsField> get registeredFields {
    _require(Role.admin);
    return _fields.values.toList();
  }

  @override
  List<ModerationEvent> moderationHistory({String? targetId}) => [
    for (final event in _moderation)
      if (targetId == null || event.targetId == targetId) event,
  ];

  final _moderation = <ModerationEvent>[];

  @override
  void setBan(String id, bool banned, {String reason = ''}) {
    _require(Role.admin);
    _ban(id, banned, reason: reason);
    notifyListeners();
  }

  void _ban(String id, bool banned, {bool automatic = false, String reason = ''}) {
    final user = _users[id];
    if (user == null || user.role == Role.admin) {
      _fail('This account cannot be moderated.');
    }
    final note = reason.trim().isNotEmpty
        ? reason.trim()
        : automatic
        ? 'Three late cancellations triggered a restriction.'
        : banned
        ? 'Account restricted by administrator.'
        : 'Account restored by administrator.';
    _users[id] = user.copyWith(
      banned: banned,
      warnings: banned ? user.warnings : 0,
      restrictionReason: banned ? note : '',
      restrictedAt: banned ? now : null,
      clearRestrictedAt: !banned,
    );
    _moderation.insert(
      0,
      ModerationEvent(
        id: _id('mod-'),
        targetType: 'user',
        targetId: id,
        recipientId: id,
        action: automatic
            ? 'autoBan'
            : banned
            ? 'ban'
            : 'unban',
        reason: note,
        actorId: _current ?? 'system',
        createdAt: now,
      ),
    );
    _notify(
      id,
      banned ? 'Account restricted' : 'Account restored',
      note,
    );
    if (banned && _current == id) {
      _sessionMessage = automatic
          ? 'Your account is restricted after three late cancellations.'
          : 'This account is restricted. Reason: $note';
      _current = null;
    }
  }

  @override
  void removeField(String id, {String reason = ''}) {
    final admin = _require(Role.admin);
    final f = field(id);
    final reviews = ratings(id);
    if (f.status == FieldStatus.removed ||
        reviews.length < 10 ||
        reviews.fold(0, (sum, r) => sum + r.stars) >= reviews.length * 2) {
      _fail('Removal requires at least 10 ratings and an average below 2.');
    }
    final note = reason.trim().isNotEmpty
        ? reason.trim()
        : 'Field removed after rating threshold review.';
    final ownerId = _owner(f).id;
    _fields[id] = f.withStatus(FieldStatus.removed);
    _moderation.insert(
      0,
      ModerationEvent(
        id: _id('mod-'),
        targetType: 'field',
        targetId: id,
        recipientId: ownerId,
        action: 'removeField',
        reason: note,
        actorId: admin.id,
        createdAt: now,
      ),
    );
    _notify(ownerId, 'Field removed', '${f.name} · $note');
    notifyListeners();
  }
}
