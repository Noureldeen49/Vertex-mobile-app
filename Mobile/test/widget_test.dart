import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:vertex/screens/location_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vertex/main.dart';
import 'package:vertex/models/vertex_models.dart';
import 'package:vertex/screens/field_details.dart';
import 'package:vertex/services/vertex_repository.dart';

import 'support/demo_data.dart';
import 'support/demo_repository.dart';

Future<DemoRepository> launch(WidgetTester tester, Size viewport) async {
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
  addTearDown(repo.dispose);
  await tester.pumpWidget(
    VertexApp(repository: repo, splashDuration: Duration.zero),
  );
  await tester.pumpAndSettle();
  return repo;
}

Future<void> tapText(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> fill(WidgetTester tester, String label, String value) async {
  final target = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(target);
  await tester.enterText(target, value);
  await tester.pumpAndSettle();
}

class _AvailabilityDemo extends DemoRepository implements LiveVertexSession {
  _AvailabilityDemo() : super(clock: () => DateTime.utc(2026, 12, 13, 7));

  final availableDates = <DateTime, List<Slot>>{};
  final failedDates = <DateTime>{};

  @override
  bool get loading => false;
  @override
  String? get connectionError => null;
  @override
  String? get recordsMessage => null;
  @override
  bool isLoading(DataFeed feed) => false;
  @override
  String? feedError(DataFeed feed) => null;
  @override
  bool availabilityLoading(DateTime day) =>
      !availableDates.containsKey(day) && !failedDates.contains(day);
  @override
  String? availabilityError(DateTime day, {String? fieldId}) =>
      failedDates.contains(day)
      ? 'Firestore is temporarily unavailable.'
      : null;
  @override
  void watchAvailability(DateTime day) {}
  @override
  void retryAvailability(DateTime day) {
    failedDates.remove(day);
    notifyListeners();
  }

  void complete(DateTime day, List<Slot> slots) {
    availableDates[day] = slots;
    notifyListeners();
  }

  void fail(DateTime day) {
    failedDates.add(day);
    notifyListeners();
  }

  @override
  List<Slot> slots(String fieldId, DateTime day, {String? moving}) =>
      availableDates[day] ?? [];

  @override
  Future<void> resendVerification() async {}
  @override
  Future<void> retryConnection() async {}
  @override
  void watchReviews(String fieldId) {}
}

void main() {
  testWidgets(
    'switching dates keeps loading, empty and failure states separate',
    (tester) async {
      final repo = _AvailabilityDemo();
      addTearDown(repo.dispose);
      await repo.login(demoEmails[Role.player]!, demoPassword);
      await tester.pumpWidget(
        MaterialApp(
          home: FieldDetails(repo: repo, fieldId: 'f1'),
        ),
      );
      await tester.pump();
      final wed = find.text('Wed, 16 Dec');
      await tester.ensureVisible(wed);
      await tester.tap(wed);
      await tester.pump();
      repo.complete(DateTime.utc(2026, 12, 13), []);
      await tester.pump();
      expect(find.bySemanticsLabel('Loading available times'), findsOneWidget);
      expect(find.text('No available slots'), findsNothing);
      repo.fail(DateTime.utc(2026, 12, 16));
      await tester.pumpAndSettle();
      expect(find.text('Could not load available times'), findsOneWidget);
      final retry = find.text('Retry availability');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pump();
      expect(find.bySemanticsLabel('Loading available times'), findsOneWidget);
      repo.complete(DateTime.utc(2026, 12, 16), []);
      await tester.pumpAndSettle();
      expect(find.text('No available slots'), findsOneWidget);
    },
  );

  testWidgets('player confirms two consecutive slots as one reservation', (
    tester,
  ) async {
    final repo = await launch(tester, const Size(390, 844));
    await tapText(tester, 'Player');
    await tapText(tester, 'District 5 Arena');
    await tapText(tester, 'See available times');
    await tapText(tester, '10:00 AM \u2013 11:00 AM');
    await tapText(tester, '11:00 AM \u2013 12:00 PM');
    expect(find.textContaining('Total duration 2 h'), findsOneWidget);
    expect(find.text('2 slots at EGP 450 per 60 min'), findsOneWidget);
    await tapText(tester, 'Confirm booking');
    expect(find.text('You’re booked'), findsOneWidget);
    final booking = repo.reservations.singleWhere(
      (booking) => booking.slot.start == DateTime.utc(2026, 12, 13, 8),
    );
    expect(booking.slotCount, 2);
    expect(booking.price, repo.field('f1').price! * 2);
  });

  testWidgets(
    'mobile player can sign in, search, save, book and view the notice',
    (tester) async {
      final repo = await launch(tester, const Size(390, 844));
      await tapText(tester, 'Player');
      expect(find.text('Book your\nnext game.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'District 5');
      await tester.pumpAndSettle();
      expect(find.text('1 venue listing'), findsOneWidget);
      final save = find.byTooltip('Save District 5 Arena');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tapText(tester, 'Saved');
      expect(repo.favorites.single.name, 'District 5 Arena');
      await tapText(tester, 'District 5 Arena');
      await tapText(tester, 'See available times');
      await tapText(tester, '10:00 AM – 11:00 AM');
      await tapText(tester, 'Confirm booking');
      expect(find.text('You’re booked'), findsOneWidget);
      await tapText(tester, 'Done');
      await tapText(tester, 'Bookings');
      expect(find.text('District 5 Arena'), findsOneWidget);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Reservation confirmed'), findsOneWidget);
      await tapText(tester, 'Mark all as read');
      expect(repo.notices.every((notice) => notice.read), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'registration validates inputs and routes verified owners to their dashboard',
    (tester) async {
      final repo = await launch(tester, const Size(360, 740));
      expect(
        find.widgetWithText(TextFormField, 'Email address'),
        findsOneWidget,
      );
      expect(find.text('Forgot password?'), findsOneWidget);
      await tapText(tester, 'Create an account');
      await tapText(tester, 'Register');
      expect(find.text('Enter a valid email address'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Amira Zaki',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email address'),
        'amira@vertex.example',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'DemoPassword123',
      );
      await fill(tester, 'Phone number', '01012345678');
      await fill(tester, 'Confirm password', 'WrongPassword123');
      await tapText(tester, 'Register');
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(repo.account, isNull);
      await fill(tester, 'Confirm password', 'DemoPassword123');
      final role = find.byType(DropdownButtonFormField<Role>);
      await tester.ensureVisible(role);
      await tester.tap(role);
      await tester.pumpAndSettle();
      await tapText(tester, 'Field owner');
      await tapText(tester, 'Register');
      expect(find.text('Verify your email address'), findsOneWidget);
      await tapText(tester, 'Verify in demo');
      expect(find.text('Dashboard'), findsWidgets);
      expect(find.text('Owner overview'), findsNothing);
      expect(
        find.text('Manage your venues, schedules and reservations.'),
        findsNothing,
      );
      expect(repo.account!.verified, isTrue);
      expect(repo.account!.phone, '+201012345678');
      await tapText(tester, 'Facilities');
      expect(find.text('No facilities yet'), findsOneWidget);
      await tapText(tester, 'Add facility');
      await tapText(tester, 'Save facility');
      expect(find.text('Required'), findsWidgets);
    },
  );

  testWidgets('wide admin can remove an eligible listing and sign out', (
    tester,
  ) async {
    final repo = await launch(tester, const Size(1280, 860));
    await tapText(tester, 'Administrator');
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Registered users'), findsOneWidget);
    await tapText(tester, 'Fields');
    await tapText(tester, 'Eligible for removal');
    await tapText(tester, 'View field details');
    await tapText(tester, 'Remove field');
    await fill(
      tester,
      'Moderation reason',
      'Average rating fell below 2.0 across 10 reviews.',
    );
    await tapText(tester, 'Remove field');
    expect(repo.field('f4').status.name, 'removed');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('No eligible fields'), findsOneWidget);
    await tapText(tester, 'Profile');
    await tapText(tester, 'Sign out');
    expect(find.widgetWithText(TextFormField, 'Email address'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile discovery carries the selected date into field details', (
    tester,
  ) async {
    await launch(tester, const Size(390, 844));
    await tapText(tester, 'Player');
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Pick date');
    await tapText(tester, '16');
    await tapText(tester, 'OK');
    await tapText(tester, 'Apply filters');
    await tapText(tester, 'District 5 Arena');
    final date = find.widgetWithText(ChoiceChip, 'Wed, 16 Dec');
    expect(tester.widget<ChoiceChip>(date).selected, isTrue);
    expect(
      tester.widget<FieldDetails>(find.byType(FieldDetails)).initialDate,
      DateTime.utc(2026, 12, 16),
    );
  });

  testWidgets('filtered field details show matching times and deposit terms', (
    tester,
  ) async {
    final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
    addTearDown(repo.dispose);
    await repo.login(demoEmails[Role.player]!, demoPassword);
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: FieldDetails(
          repo: repo,
          fieldId: 'f2',
          initialDate: DateTime.utc(2026, 12, 14),
          initialMinute: 720,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Venue deposit · EGP 150'), findsOneWidget);
    expect(find.textContaining('If confirmed now, due'), findsOneWidget);
    expect(find.text('12:00 PM – 1:00 PM'), findsOneWidget);
    expect(find.text('1:00 PM – 2:00 PM'), findsNothing);
    expect(find.text('Confirm booking'), findsNothing);
    final clear = find.byTooltip('Show all start times');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('1:00 PM – 2:00 PM'), findsOneWidget);
  });

  testWidgets(
    'mobile owner creates a facility and configures a separate field',
    (tester) async {
      final repo = await launch(tester, const Size(390, 844));
      await tapText(tester, 'Field owner');
      await tapText(tester, 'Facilities');
      await tapText(tester, 'Add facility');
      await fill(tester, 'Facility name', 'Cairo Test Venue');
      await fill(tester, 'Governorate', 'Cairo');
      await fill(tester, 'District', 'Maadi');
      await fill(tester, 'Full Address', 'Road 9');
      final selectMap = find.text('Select Location on Map');
      await tester.ensureVisible(selectMap);
      await tester.tap(selectMap);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final picker = tester.element(find.byType(LocationPicker));
      Navigator.pop(picker, const LatLng(29.96, 31.25));
      await tester.pumpAndSettle();
      expect(find.text('Location selected'), findsOneWidget);
      expect(find.text('29.960000, 31.250000'), findsOneWidget);
      await tapText(tester, 'Parking');
      await tapText(tester, 'Floodlights');
      await tapText(tester, 'Football');
      await tapText(tester, 'Save facility');
      final venue = repo.ownedFacilities.singleWhere(
        (facility) => facility.name == 'Cairo Test Venue',
      );
      expect(venue.sports, {Sport.football});
      expect((venue.latitude, venue.longitude), (29.96, 31.25));
      expect(venue.amenities, ['Parking', 'Floodlights']);
      await tapText(tester, 'Cairo Test Venue');
      await tapText(tester, 'Add field');
      await fill(tester, 'Field name', 'Test Pitch');
      await tapText(tester, '5-a-side');
      await tapText(tester, '11-a-side');
      await fill(tester, 'Price per slot (EGP)', '500.50');
      await fill(tester, 'Field rules', 'Turf shoes only');
      await tapText(tester, 'Mon');
      await tapText(tester, 'Save hours');
      await fill(tester, 'Slot duration (minutes)', '90');
      await tapText(tester, 'Require an external deposit');
      await fill(tester, 'Deposit amount (EGP)', '100');
      await fill(tester, 'Payment number or contact', '01000000000');
      await fill(tester, 'Payment instructions', 'Contact the venue.');
      await fill(tester, 'Minutes after confirmation', '120');
      await tapText(tester, 'Save field');
      final field = repo.ownedFields.singleWhere(
        (field) => field.name == 'Test Pitch',
      );
      expect(field.facilityId, venue.id);
      expect(field.sport, Sport.football);
      expect(field.format, 11);
      expect(field.price, 500.5);
      expect(field.schedule!.minutes, 90);
      expect(field.schedule!.hours.keys, [DateTime.monday]);
      expect(field.rules, 'Turf shoes only');
      expect(field.deposit!.window, const Duration(hours: 2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'owner opens a specific reservation and cancels an overdue deposit',
    (tester) async {
      final repo = await launch(tester, const Size(360, 740));
      await tapText(tester, 'Field owner');
      await tapText(tester, 'The Glass Court');
      expect(find.text('Reservation VX-1002'), findsOneWidget);
      expect(find.text('Omar Hassan'), findsOneWidget);
      await tapText(tester, 'Cancel unpaid reservation');
      await tapText(tester, 'Confirm unpaid cancellation');
      expect(
        repo.reservations.singleWhere((b) => b.id == 'VX-1002').cancelled,
        isTrue,
      );
      expect(find.text('Cancelled'), findsOneWidget);
      expect(repo.notices.first.title, 'Reservation cancelled');
    },
  );

  testWidgets(
    'mobile admin opens facility details and bans then restores an owner',
    (tester) async {
      final repo = await launch(tester, const Size(390, 844));
      await tapText(tester, 'Administrator');
      await tapText(tester, 'Fields');
      await tapText(tester, 'District 5 Arena');
      expect(find.textContaining('Map location · 30.0205'), findsOneWidget);
      expect(find.text('Floodlights'), findsOneWidget);
      expect(find.text('Remove field'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapText(tester, 'Users');
      await tapText(tester, 'Mariam Saleh');
      await tapText(tester, 'Ban account');
      await fill(tester, 'Moderation reason', 'Repeated policy violation.');
      await tapText(tester, 'Ban account');
      expect(repo.accounts.singleWhere((a) => a.id == 'o1').banned, isTrue);
      await tapText(tester, 'Unban account');
      await fill(tester, 'Moderation reason', 'Issue resolved with owner.');
      await tapText(tester, 'Unban account');
      expect(repo.accounts.singleWhere((a) => a.id == 'o1').banned, isFalse);
    },
  );

  testWidgets(
    'late cancellation warnings are actionable on a phone and the third ends the session',
    (tester) async {
      final repo = await launch(tester, const Size(390, 844));
      await tapText(tester, 'Player');
      final slots = repo
          .slots('f1', DateTime.utc(2026, 12, 13))
          .take(3)
          .toList();
      for (final slot in slots) {
        await repo.book('f1', slot);
      }
      await tester.pumpAndSettle();
      await tapText(tester, 'Bookings');
      for (var count = 1; count <= 3; count++) {
        await tapText(tester, 'District 5 Arena');
        await tapText(tester, 'Cancel reservation');
        expect(
          find.textContaining('within 24 hours and adds a warning'),
          findsOneWidget,
        );
        await tapText(tester, 'Cancel reservation');
        if (count < 3) {
          expect(repo.account!.warnings, count);
          expect(
            find.text(
              'Reservation cancelled. Late cancellation warning $count of 3.',
            ),
            findsOneWidget,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
      }
      expect(repo.account, isNull);
      expect(
        find.text('Your account is restricted after three late cancellations.'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(TextFormField, 'Email address'),
        findsOneWidget,
      );
    },
  );
}
