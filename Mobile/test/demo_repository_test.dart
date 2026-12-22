import 'package:flutter_test/flutter_test.dart';
import 'package:vertex/models/vertex_models.dart';

import 'support/demo_data.dart';
import 'support/demo_repository.dart';

import 'package:vertex/utils/egypt_time.dart';

void main() {
  late DemoRepository repo;
  late DateTime now;
  final day = DateTime.utc(2026, 12, 13);
  Future<void> signIn(Role role) => repo.login(demoEmails[role]!, demoPassword);

  setUp(() {
    now = DateTime.utc(2026, 12, 13, 7);
    repo = DemoRepository(clock: () => now);
  });

  tearDown(() => repo.dispose());

  test(
    'registration, verification, role restrictions and password reset expiry',
    () async {
      await expectLater(
        repo.register(
          'Test',
          'test@example.com',
          demoPassword,
          Role.admin,
          '01012345678',
        ),
        throwsA(isA<VertexException>()),
      );
      await repo.register(
        'Test',
        'test@example.com',
        demoPassword,
        Role.owner,
        '01012345678',
      );
      expect(repo.account!.verified, isFalse);
      expect(() => repo.ownedFields, throwsA(isA<VertexException>()));
      await repo.verifyEmail();
      expect(repo.ownedFields, isEmpty);
      await repo.requestReset('test@example.com');
      now = now.add(const Duration(minutes: 30));
      await expectLater(
        repo.resetPassword('test@example.com', 'NewPass2026'),
        throwsA(isA<VertexException>()),
      );
      await repo.requestReset('test@example.com');
      await repo.resetPassword('test@example.com', 'NewPass2026');
      repo.logout();
      await expectLater(
        repo.login('test@example.com', demoPassword),
        throwsA(isA<VertexException>()),
      );
      await repo.login('test@example.com', 'NewPass2026');
      expect(repo.account!.role, Role.owner);
    },
  );

  test(
    'discovery filters use Cairo date, supported format, and open times',
    () async {
      await signIn(Role.player);
      final result = repo.discover(
        FieldFilter(
          query: 'district 5',
          governorate: 'cairo',
          district: 'new cairo',
          sport: Sport.football,
          format: 5,
          maxPrice: 500,
          date: day,
          minute: 600,
        ),
      );
      expect(result.map((f) => f.id), ['f1']);
      expect(repo.discover(FieldFilter(date: day, minute: 480)), isEmpty);
      repo.toggleFavorite('f1');
      expect(repo.favorites.single.id, 'f1');
      repo.toggleFavorite('f1');
      expect(repo.favorites, isEmpty);
    },
  );

  test(
    '20 local contenders produce one confirmation and notify both roles',
    () async {
      await signIn(Role.player);
      final slot = repo.slots('f1', day).first;
      final outcomes = await Future.wait(
        List.generate(20, (_) async {
          try {
            await repo.book('f1', slot);
            return true;
          } on VertexException {
            return false;
          }
        }),
      );
      expect(outcomes.where((confirmed) => confirmed), hasLength(1));
      expect(repo.slots('f1', day).any(slot.matches), isFalse);
      expect(repo.notices.first.title, 'Reservation confirmed');
      await signIn(Role.owner);
      final b = repo.reservations.firstWhere((b) => b.slot.matches(slot));
      expect(repo.customerFor(b).id, 'p1');
      expect(repo.notices.first.title, 'Reservation confirmed');
      repo.markRead();
      expect(repo.notices.every((notice) => notice.read), isTrue);
    },
  );

  test('rescheduling and listing edits preserve agreed terms and protect confirmed slots', () async {
    await signIn(Role.player);
    final original = repo.reservations.firstWhere((b) => b.id == 'VX-1002');
    await signIn(Role.owner);
    expect(
      () => repo.setBlocked('f2', original.slot, true),
      throwsA(isA<VertexException>()),
    );
    final f = repo.field('f2');
    repo.saveField(
      SportsField(
        id: f.id,
        facilityId: f.facilityId,
        name: 'Renamed court',
        sport: f.sport,
        price: 999,
        schedule: f.schedule,
      ),
    );
    await signIn(Role.player);
    final updated = await repo.reschedule(
      original.id,
      repo.slots('f2', day.add(const Duration(days: 3))).first,
    );
    expect(updated.price, original.price);
    expect(updated.fieldName, original.fieldName);
    expect(updated.deposit, original.deposit);
    expect(updated.deadline, original.deadline);
    expect(
      repo
          .slots('f2', cairoDay(inCairo(original.slot.start)))
          .any(original.slot.matches),
      isTrue,
    );
    repo.cancel(updated.id);
    expect(repo.account!.warnings, 0);
  });

  test('block and unblock, automatic ban after three late cancellations, admin reset', () async {
    await signIn(Role.owner);
    final slot = repo.slots('f1', day).first;
    repo.setBlocked('f1', slot, true);
    await signIn(Role.player);
    await expectLater(repo.book('f1', slot), throwsA(isA<VertexException>()));
    await signIn(Role.owner);
    repo.setBlocked('f1', slot, false);
    await signIn(Role.player);
    for (var count = 0; count < 3; count++) {
      final booking = await repo.book('f1', slot);
      repo.cancel(booking.id);
    }
    expect(repo.account, isNull);
    await expectLater(signIn(Role.player), throwsA(isA<VertexException>()));
    await signIn(Role.admin);
    expect(repo.accounts.firstWhere((user) => user.id == 'p1').warnings, 3);
    repo.setBan('p1', false);
    await signIn(Role.player);
    expect(repo.account!.warnings, 0);
    expect(
      repo.notices.where((n) => n.title == 'Late cancellation warning'),
      hasLength(3),
    );
  });

  test('owner unpaid cancellation, completed-rating eligibility and admin moderation', () async {
    await signIn(Role.owner);
    expect(() => repo.cancel('VX-1002'), throwsA(isA<VertexException>()));
    repo.cancel('VX-1002', unpaidOutsideVertex: true);
    await signIn(Role.player);
    expect(repo.account!.warnings, 0);
    repo.rate('VX-1001', 4, 'Great lights.');
    expect(() => repo.rate('VX-1001', 5, ''), throwsA(isA<VertexException>()));
    expect(repo.ratings('f1').last.comment, 'Great lights.');
    await signIn(Role.admin);
    expect(() => repo.removeField('f1'), throwsA(isA<VertexException>()));
    repo.removeField('f4');
    repo.setBan('o1', true);
    await signIn(Role.player);
    expect(repo.discover(const FieldFilter()), isEmpty);
    await signIn(Role.admin);
    repo.setBan('o1', false);
    await signIn(Role.player);
    expect(repo.discover(const FieldFilter()).map((f) => f.id), [
      'f1',
      'f2',
      'f3',
    ]);
  });

  test('Egypt time accounts for summer offset and the spring clock jump', () {
    expect(timeLabel(DateTime.utc(2026, 12, 13, 8)), '10:00 AM');
    expect(timeLabel(DateTime.utc(2026, 7, 13, 8)), '11:00 AM');
    expect(atMinute(DateTime.utc(2026, 4, 24), 0), isNull);
    expect(
      atMinute(DateTime.utc(2026, 4, 24), 60),
      DateTime.utc(2026, 4, 23, 22),
    );
  });

  test('EGP inputs preserve up to two decimal places', () {
    expect(parseEgp('620.50'), 620.5);
    expect(money(parseEgp('620.50')!), 'EGP 620.50');
    expect(parseEgp('1.001'), isNull);
    expect(parseEgp('-1'), isNull);
  });

  test('exact 24-hour cutoff blocks modification and counts as late', () async {
    await signIn(Role.player);
    final b = repo.reservations.singleWhere((b) => b.id == 'VX-1002');
    now = b.slot.start.subtract(const Duration(hours: 24));
    final nextDay = cairoDay(inCairo(b.slot.start), 1);
    final replacement = repo.slots(b.fieldId, nextDay).first;
    expect(repo.slots(b.fieldId, nextDay, moving: b.id), isEmpty);
    await expectLater(
      repo.reschedule(b.id, replacement),
      throwsA(isA<VertexException>()),
    );
    repo.cancel(b.id);
    expect(repo.account!.warnings, 1);
    expect(repo.notices.first.title, 'Late cancellation warning');
  });

  test(
    'deposit deadline must precede kickoff and does not delay confirmation',
    () async {
      await signIn(Role.player);
      final cutoff = atMinute(day, 11 * 60)!;
      final end = atMinute(day, 12 * 60)!;
      await expectLater(
        repo.book('f2', Slot(cutoff, end)),
        throwsA(isA<VertexException>()),
      );
      final slot = repo.slots('f2', day).first;
      final b = await repo.book('f2', slot);
      expect(b.deadline, cutoff);
      expect(b.status(now), BookingStatus.upcoming);
      expect(repo.notices.first.title, 'Reservation confirmed');
    },
  );

  test(
    'a reschedule preview cannot ignore another customer reservation',
    () async {
      await signIn(Role.player);
      final futureDay = cairoDay(day, 3);
      final booking = await repo.book('f1', repo.slots('f1', futureDay).first);
      await repo.login('nour@vertex.example', demoPassword);
      expect(repo.slots('f1', futureDay, moving: booking.id), isEmpty);
      expect(repo.slots('f1', futureDay).any(booking.slot.matches), isFalse);
    },
  );

  test(
    'format, price, hours and deactivation preserve existing terms and history',
    () async {
      await signIn(Role.player);
      final original = await repo.book(
        'f1',
        repo.slots('f1', cairoDay(day, 3)).first,
      );
      await signIn(Role.owner);
      final f = repo.field('f1');
      repo.saveField(
        SportsField(
          id: f.id,
          facilityId: f.facilityId,
          name: f.name,
          sport: f.sport,
          format: 11,
          price: 900,
          schedule: Schedule({
            for (var i = 1; i <= 7; i++) i: const DailyHours(540, 1380),
          }, 90),
        ),
      );
      expect(
        repo.slots('f1', cairoDay(day, 3)).any(original.slot.overlaps),
        isFalse,
      );
      repo.deactivate('f1');
      await signIn(Role.player);
      expect(
        repo.discover(const FieldFilter()).any((field) => field.id == 'f1'),
        isFalse,
      );
      final retained = repo.reservations.singleWhere(
        (b) => b.id == original.id,
      );
      expect(retained.slot.matches(original.slot), isTrue);
      expect(retained.price, 450);
      expect(retained.format, 5);
      expect(retained.cancelled, isFalse);
    },
  );
}
