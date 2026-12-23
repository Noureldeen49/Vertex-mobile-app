import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vertex/main.dart';
import 'package:vertex/models/vertex_models.dart';
import 'package:vertex/theme/vertex_theme.dart';
import 'package:vertex/widgets/common.dart';

import 'support/demo_data.dart';
import 'support/demo_repository.dart';

Future<DemoRepository> _launchAdmin(
  WidgetTester tester,
  Size viewport, {
  ThemeMode initialMode = ThemeMode.light,
}) async {
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repo = DemoRepository(clock: () => DateTime.utc(2026, 12, 13, 7));
  addTearDown(repo.dispose);
  final theme = ThemeController(
    reader: () async => initialMode == ThemeMode.dark ? 'dark' : 'light',
    writer: (_) async {},
  );
  addTearDown(theme.dispose);
  await theme.load();
  await tester.pumpWidget(
    VertexApp(
      repository: repo,
      themeController: theme,
      splashDuration: Duration.zero,
    ),
  );
  await tester.pumpAndSettle();
  final adminButton = find.text('Administrator').last;
  await tester.ensureVisible(adminButton);
  await tester.tap(adminButton);
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String label, String value) async {
  final target = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(target);
  await tester.enterText(target, value);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Admin Dashboard displays real statistics and quick navigation without SRS banner',
    (tester) async {
      final repo = await _launchAdmin(tester, const Size(390, 844));
      final accounts = repo.accounts;
      expect(find.text('Registered users'), findsOneWidget);
      expect(find.text('Players'), findsOneWidget);
      expect(find.text('Field owners'), findsOneWidget);
      expect(find.text('Banned accounts'), findsOneWidget);
      expect(find.text('Administrators'), findsOneWidget);
      expect(find.text('Registered fields'), findsOneWidget);
      expect(find.text('Eligible for removal'), findsOneWidget);
      expect(
        find.textContaining('Independent field suspension is not part of the approved SRS baseline'),
        findsNothing,
      );
      expect(find.text('${accounts.length}'), findsWidgets);
      expect(find.text('No moderation actions yet'), findsOneWidget);

      await _tap(tester, 'Manage users');
      expect(find.text('Registered accounts'), findsOneWidget);
      await _tap(tester, 'Dashboard');
      await _tap(tester, 'Manage fields');
      expect(find.text('Fields and ratings'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Admin Users supports search, role/status filters, and desktop DataTable',
    (tester) async {
      await _launchAdmin(tester, const Size(1280, 860));
      await _tap(tester, 'Users');
      expect(find.byType(DataTable), findsOneWidget);

      // Filter by role
      final ownerChip = find.widgetWithText(ChoiceChip, 'Field owner');
      await tester.ensureVisible(ownerChip);
      await tester.tap(ownerChip);
      await tester.pumpAndSettle();
      expect(find.text('Mariam Saleh'), findsOneWidget);
      expect(find.text('Omar Hassan'), findsNothing);

      // Search by email
      final allRolesChip = find.widgetWithText(ChoiceChip, 'All roles');
      await tester.ensureVisible(allRolesChip);
      await tester.tap(allRolesChip);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'player@');
      await tester.pumpAndSettle();
      expect(find.text('Omar Hassan'), findsOneWidget);
      expect(find.text('Mariam Saleh'), findsNothing);

      // Clear search and verify empty banned filter
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      final bannedChip = find.widgetWithText(ChoiceChip, 'Banned');
      await tester.ensureVisible(bannedChip);
      await tester.tap(bannedChip);
      await tester.pumpAndSettle();
      expect(find.text('No banned accounts'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Admin ban requires reason, updates history, and exposes reason to banned user',
    (tester) async {
      final repo = await _launchAdmin(tester, const Size(390, 844));
      await _tap(tester, 'Users');
      expect(find.byType(DataTable), findsNothing);
      await _tap(tester, 'Omar Hassan');
      expect(find.text('Phone number'), findsOneWidget);
      expect(find.text('Late cancellation warnings'), findsOneWidget);
      expect(find.text('0 of 3'), findsOneWidget);

      // Empty reason is rejected by dialog form validation.
      await _tap(tester, 'Ban account');
      await _tap(tester, 'Ban account');
      expect(find.text('Enter a reason for this action'), findsOneWidget);
      expect(repo.accounts.singleWhere((a) => a.id == 'p1').banned, isFalse);

      // Submitting a reason bans the account and writes moderation history.
      await _fill(tester, 'Moderation reason', 'Confirmed terms abuse.');
      await _tap(tester, 'Ban account');
      final banned = repo.accounts.singleWhere((a) => a.id == 'p1');
      expect(banned.banned, isTrue);
      expect(banned.restrictionReason, 'Confirmed terms abuse.');
      expect(find.text('Active restriction reason'), findsOneWidget);
      expect(find.textContaining('Confirmed terms abuse.'), findsWidgets);
      expect(find.text('Account restricted'), findsOneWidget);

      // Sign out and confirm banned user sees the restriction reason on login.
      repo.logout();
      await tester.pumpAndSettle();
      await expectLater(
        () => repo.login(demoEmails[Role.player]!, demoPassword),
        throwsA(
          isA<VertexException>().having(
            (e) => e.message,
            'message',
            contains('Confirmed terms abuse.'),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Admin Fields filters, shows details, blocks ineligible removal, and notifies owner on removal',
    (tester) async {
      final repo = await _launchAdmin(
        tester,
        const Size(1280, 860),
        initialMode: ThemeMode.dark,
      );
      await _tap(tester, 'Fields');
      expect(find.byType(DataTable), findsOneWidget);

      // Search by facility name
      await tester.enterText(find.byType(TextField), 'Baseline');
      await tester.pumpAndSettle();
      expect(find.text('Baseline Indoor Padel'), findsOneWidget);
      expect(find.text('District 5 Arena'), findsNothing);

      // Open eligible field details in Dark Mode
      await _tap(tester, 'View field details');
      expect(find.text('Facility information'), findsOneWidget);
      expect(
        find.textContaining('Eligible for removal under SRS FR20'),
        findsOneWidget,
      );
      expect(
        find.textContaining('requires owner approval before enabling'),
        findsOneWidget,
      );
      final image = tester.widget<VenueImage>(find.byType(VenueImage));
      expect(image.fit, BoxFit.contain);

      // Require reason before removal
      await _tap(tester, 'Remove field');
      await _tap(tester, 'Remove field');
      expect(find.text('Enter a reason for this action'), findsOneWidget);
      expect(repo.field('f4').status, FieldStatus.active);

      await _fill(
        tester,
        'Moderation reason',
        'Persistent safety complaints below 2.0 stars.',
      );
      await _tap(tester, 'Remove field');
      expect(repo.field('f4').status, FieldStatus.removed);
      expect(find.text('Field removed'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify owner receives a notification containing the reason.
      final ownerId = repo.facility(repo.field('f4').facilityId).ownerId;
      final ownerEmail = repo.accounts.singleWhere((a) => a.id == ownerId).email;
      repo.logout();
      await repo.login(ownerEmail, demoPassword);
      expect(
        repo.notices.any(
          (n) =>
              n.title == 'Field removed' &&
              n.body.contains('Persistent safety complaints below 2.0 stars.'),
        ),
        isTrue,
      );
    },
  );
}
