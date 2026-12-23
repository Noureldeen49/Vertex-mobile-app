import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vertex/models/vertex_models.dart';
import 'package:vertex/screens/discover.dart';
import 'package:vertex/screens/field_details.dart';
import 'package:vertex/screens/reservations.dart';
import 'package:vertex/theme/vertex_theme.dart';
import 'package:vertex/widgets/common.dart';

import 'support/demo_data.dart';
import 'support/demo_repository.dart';

Future<void> _tapSlot(WidgetTester tester, String label) async {
  final target = find.widgetWithText(ChoiceChip, label);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Discover, Saved, and Field Details display images with BoxFit.contain',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await repo.login(demoEmails[Role.player]!, demoPassword);
      repo.toggleFavorite('f1');

      for (final screen in <Widget>[
        Scaffold(body: DiscoverScreen(repo: repo)),
        Scaffold(body: FavoritesScreen(repo: repo, discover: () {})),
        FieldDetails(repo: repo, fieldId: 'f1'),
      ]) {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await tester.pumpWidget(
          MaterialApp(theme: vertexTheme(), home: screen),
        );
        await tester.pumpAndSettle();
        final containImages = find.byWidgetPredicate(
          (w) => w is VenueImage && w.fit == BoxFit.contain,
        );
        expect(containImages, findsWidgets);
        expect(tester.takeException(), isNull);
      }
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'external payment disclosure is removed from Field Details but kept on BookingConfirmed',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await repo.login(demoEmails[Role.player]!, demoPassword);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: FieldDetails(
            repo: repo,
            fieldId: 'f2',
            initialDate: DateTime.utc(2026, 12, 14),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Venue deposit · EGP 150'), findsOneWidget);
      expect(
        find.text('Arrange payment directly with the venue outside VERTEX.'),
        findsNothing,
      );

      final slot = repo.slots('f2', DateTime.utc(2026, 12, 14)).first;
      final booking = await repo.book('f2', slot);
      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: BookingConfirmed(booking: booking, moved: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Arrange payment directly with the venue outside VERTEX.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'direct multi-slot selection supports 3 consecutive slots, live price updates, shrink, clear, and blocks gaps',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      await repo.login(demoEmails[Role.player]!, demoPassword);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: FieldDetails(
            repo: repo,
            fieldId: 'f1',
            initialDate: DateTime.utc(2026, 12, 14),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dropdown selector is gone.
      expect(find.text('Consecutive slots'), findsNothing);

      // Select 3 consecutive slots: 9–10, 10–11, 11–12.
      await _tapSlot(tester, '9:00 AM \u2013 10:00 AM');
      expect(find.text('Total duration 1 h'), findsOneWidget);
      expect(find.text('EGP 450'), findsWidgets);

      await _tapSlot(tester, '10:00 AM \u2013 11:00 AM');
      expect(find.text('Total duration 2 h'), findsOneWidget);
      expect(find.text('EGP 900'), findsWidgets);

      await _tapSlot(tester, '11:00 AM \u2013 12:00 PM');
      expect(find.text('Total duration 3 h'), findsOneWidget);
      expect(find.text('3 slots at EGP 450 per 60 min'), findsOneWidget);
      expect(find.text('EGP 1350'), findsWidgets);

      // Middle deselection keeps range consecutive and shows guidance.
      await _tapSlot(tester, '10:00 AM \u2013 11:00 AM');
      expect(find.text('Total duration 3 h'), findsOneWidget);
      expect(find.textContaining('start or end'), findsOneWidget);

      // Shrink from start -> 2 slots (10–12).
      await _tapSlot(tester, '9:00 AM \u2013 10:00 AM');
      expect(find.text('Total duration 2 h'), findsOneWidget);
      expect(find.text('EGP 900'), findsWidgets);

      // Extend back from start -> 3 slots (9–12) and confirm booking.
      await _tapSlot(tester, '9:00 AM \u2013 10:00 AM');
      expect(find.text('Total duration 3 h'), findsOneWidget);
      final confirm = find.widgetWithText(FilledButton, 'Confirm booking');
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      final saved = repo.reservations.singleWhere(
        (b) => b.slot.start == DateTime.utc(2026, 12, 14, 7),
      );
      expect(saved.slotCount, 3);
      expect(saved.duration, const Duration(hours: 3));
      expect(saved.price, 1350);
      expect(find.text('You’re booked'), findsOneWidget);

      // Verify booking appears in both Player and Field Owner reservations.
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('player-bookings'),
          theme: vertexTheme(),
          home: Scaffold(body: ReservationsScreen(repo: repo, owner: false)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('3 h'), findsOneWidget);
      expect(find.textContaining('EGP 1350'), findsOneWidget);

      await repo.login(demoEmails[Role.owner]!, demoPassword);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('owner-bookings'),
          theme: vertexTheme(),
          home: Scaffold(body: ReservationsScreen(repo: repo, owner: true)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('3 h'), findsOneWidget);
      expect(find.textContaining('EGP 1350'), findsOneWidget);
    },
  );

  testWidgets(
    'non-consecutive slot selection across a blocked slot is prevented and live conflicts invalidate selection',
    (tester) async {
      final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
      addTearDown(repo.dispose);
      final day = DateTime.utc(2026, 12, 14);

      // Owner blocks 10:00–11:00 AM creating a gap between 9–10 and 11–12.
      await repo.login(demoEmails[Role.owner]!, demoPassword);
      final blockedSlot = Slot(
        DateTime.utc(2026, 12, 14, 8),
        DateTime.utc(2026, 12, 14, 9),
      );
      repo.setBlocked('f1', blockedSlot, true);

      await repo.login(demoEmails[Role.player]!, demoPassword);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: FieldDetails(repo: repo, fieldId: 'f1', initialDate: day),
        ),
      );
      await tester.pumpAndSettle();

      await _tapSlot(tester, '9:00 AM \u2013 10:00 AM');
      expect(find.text('Total duration 1 h'), findsOneWidget);

      // Attempting to select 11:00–12:00 across blocked 10:00–11:00 is blocked.
      await _tapSlot(tester, '11:00 AM \u2013 12:00 PM');
      expect(find.text('Total duration 1 h'), findsOneWidget);
      expect(
        find.textContaining('Select consecutive available time slots'),
        findsOneWidget,
      );

      // Live conflict: another reservation takes 9:00–10:00 while user has it selected.
      final slot9to10 = Slot(
        DateTime.utc(2026, 12, 14, 7),
        DateTime.utc(2026, 12, 14, 8),
      );
      await repo.book('f1', slot9to10);
      await tester.pumpAndSettle();

      // Confirm button resets because selection is no longer available.
      expect(find.text('Confirm booking'), findsNothing);
      expect(find.text('See available times'), findsOneWidget);
    },
  );

  test('concurrent multi-slot booking attempts cannot overlap', () async {
    final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
    addTearDown(repo.dispose);
    await repo.login(demoEmails[Role.player]!, demoPassword);

    final twoHour = Slot(
      DateTime.utc(2026, 12, 14, 8),
      DateTime.utc(2026, 12, 14, 10),
    );
    final overlapping = Slot(
      DateTime.utc(2026, 12, 14, 9),
      DateTime.utc(2026, 12, 14, 11),
    );
    final results = await Future.wait([
      repo.book('f1', twoHour).then((_) => true, onError: (_) => false),
      repo.book('f1', overlapping).then((_) => true, onError: (_) => false),
    ]);
    expect(results.where((ok) => ok), hasLength(1));
  });
}
