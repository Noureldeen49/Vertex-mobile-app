import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vertex/main.dart';
import 'package:vertex/models/vertex_models.dart';
import 'package:vertex/screens/admin.dart';
import 'package:vertex/screens/auth.dart';
import 'package:vertex/screens/discover.dart';
import 'package:vertex/screens/owner.dart';
import 'package:vertex/screens/profile.dart';
import 'package:vertex/screens/reservations.dart';
import 'package:vertex/services/vertex_repository.dart';
import 'package:vertex/theme/vertex_theme.dart';
import 'package:vertex/widgets/common.dart';

import 'support/demo_repository.dart';

class _ControlledLiveRepo extends DemoRepository
    implements LiveVertexSession {
  _ControlledLiveRepo() : super(clock: () => DateTime.utc(2026, 12, 13, 7));

  bool _loading = false;
  String? _connectionError;
  String? _recordsMessage;
  String? _sessionMsg;
  Account? _overrideAccount;
  final Set<DataFeed> _loadingFeeds = {};
  final Map<DataFeed, String> _feedErrors = {};
  bool _emptyData = false;

  @override
  Account? get account => _overrideAccount ?? super.account;
  @override
  String? get sessionMessage => _sessionMsg ?? super.sessionMessage;
  @override
  bool get loading => _loading;
  @override
  String? get connectionError => _connectionError;
  @override
  String? get recordsMessage => _recordsMessage;
  @override
  bool isLoading(DataFeed feed) => _loadingFeeds.contains(feed);
  @override
  String? feedError(DataFeed feed) => _feedErrors[feed];

  @override
  List<SportsField> discover(FieldFilter filter) =>
      _emptyData ? const [] : super.discover(filter);
  @override
  List<SportsField> get favorites => _emptyData ? const [] : super.favorites;
  @override
  List<Facility> get ownedFacilities =>
      _emptyData ? const [] : super.ownedFacilities;
  @override
  List<SportsField> get ownedFields =>
      _emptyData ? const [] : super.ownedFields;
  @override
  List<Reservation> get reservations =>
      _emptyData ? const [] : super.reservations;
  @override
  List<VertexNotice> get notices => _emptyData ? const [] : super.notices;
  @override
  List<Account> get accounts => _emptyData ? const [] : super.accounts;
  @override
  List<SportsField> get registeredFields =>
      _emptyData ? const [] : super.registeredFields;

  void setSessionState({
    bool? loading,
    String? connectionError,
    String? sessionMessage,
    Account? account,
  }) {
    if (loading != null) _loading = loading;
    _connectionError = connectionError;
    _sessionMsg = sessionMessage;
    _overrideAccount = account;
    notifyListeners();
  }

  void setFeedState(
    DataFeed feed, {
    bool loading = false,
    String? error,
    bool emptyData = true,
  }) {
    _emptyData = emptyData;
    if (loading) {
      _loadingFeeds.add(feed);
    } else {
      _loadingFeeds.remove(feed);
    }
    if (error != null) {
      _feedErrors[feed] = error;
    } else {
      _feedErrors.remove(feed);
    }
    notifyListeners();
  }

  @override
  bool availabilityLoading(DateTime day) => false;
  @override
  String? availabilityError(DateTime day, {String? fieldId}) => null;
  @override
  void retryAvailability(DateTime day) {}
  @override
  Future<void> resendVerification() async {}
  @override
  Future<void> retryConnection() async {
    _connectionError = null;
    notifyListeners();
  }

  @override
  void watchAvailability(DateTime day) {}
  @override
  void watchReviews(String fieldId) {}
}

void main() {
  testWidgets(
    'session gate shows branded loading during signup transition and real errors when failed',
    (tester) async {
      final repo = _ControlledLiveRepo();
      addTearDown(repo.dispose);
      repo.setSessionState(loading: true);

      await tester.pumpWidget(
        VertexApp(repository: repo, splashDuration: Duration.zero),
      );
      await tester.pump();

      expect(find.byType(BrandedLoadingScreen), findsOneWidget);
      expect(find.text('Loading your session…'), findsOneWidget);
      expect(find.textContaining('incomplete'), findsNothing);
      expect(find.text('Could not load your session'), findsNothing);

      // Simulate profile creation finishing -> routes cleanly to VerifyScreen.
      repo.setSessionState(
        loading: false,
        account: const Account(
          id: 'u-new',
          name: 'New Player',
          email: 'new@vertex.example',
          role: Role.player,
          verified: false,
        ),
      );
      await tester.pump();

      expect(find.byType(VerifyScreen), findsOneWidget);
      expect(find.text('Verify your email address'), findsOneWidget);

      // Real connection errors remain clearly visible.
      repo.setSessionState(
        loading: false,
        connectionError: 'Firestore is temporarily unavailable.',
      );
      await tester.pump();

      expect(find.text('Could not load your session'), findsOneWidget);
      expect(
        find.text('Firestore is temporarily unavailable.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
    },
  );

  testWidgets(
    'VerifyScreen surfaces session messages like failed verification email sends',
    (tester) async {
      final repo = _ControlledLiveRepo();
      addTearDown(repo.dispose);
      repo.setSessionState(
        loading: false,
        account: const Account(
          id: 'u-new',
          name: 'New User',
          email: 'new@vertex.example',
          role: Role.owner,
          verified: false,
        ),
        sessionMessage:
            'Verification email could not be sent. Use Resend verification email to retry.',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: VerifyScreen(repo: repo),
        ),
      );
      await tester.pump();

      expect(
        find.text(
          'Verification email could not be sent. Use Resend verification email to retry.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Player Discover and Favorites separate loading, error, and empty states',
    (tester) async {
      final repo = _ControlledLiveRepo();
      addTearDown(repo.dispose);
      repo.setSessionState(
        account: const Account(
          id: 'p1',
          name: 'Player One',
          email: 'p@vertex.example',
          role: Role.player,
          verified: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: repo,
              builder: (_, _) => DiscoverScreen(repo: repo),
            ),
          ),
        ),
      );

      repo.setFeedState(DataFeed.catalogue, loading: true);
      await tester.pump();
      expect(find.text('Loading available fields…'), findsOneWidget);
      expect(find.text('No fields found'), findsNothing);

      repo.setFeedState(DataFeed.catalogue, error: 'Permission denied.');
      await tester.pump();
      expect(find.text('Could not load fields'), findsOneWidget);
      expect(find.text('Permission denied.'), findsOneWidget);

      repo.setFeedState(DataFeed.catalogue);
      await tester.pump();
      expect(find.text('No fields found'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: repo,
              builder: (_, _) => FavoritesScreen(repo: repo, discover: () {}),
            ),
          ),
        ),
      );

      repo.setFeedState(DataFeed.favorites, loading: true);
      await tester.pump();
      expect(find.text('Loading saved fields…'), findsOneWidget);
      expect(find.text('No saved fields yet'), findsNothing);

      repo.setFeedState(DataFeed.favorites);
      await tester.pump();
      expect(find.text('No saved fields yet'), findsOneWidget);
    },
  );

  testWidgets(
    'Owner dashboard, facilities, and reservations separate loading, error, and empty states',
    (tester) async {
      final repo = _ControlledLiveRepo();
      addTearDown(repo.dispose);
      repo.setSessionState(
        account: const Account(
          id: 'o1',
          name: 'Owner One',
          email: 'o@vertex.example',
          role: Role.owner,
          verified: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: repo,
              builder: (_, _) => OwnerDashboard(
                repo: repo,
                manage: () {},
                bookings: () {},
              ),
            ),
          ),
        ),
      );

      repo.setFeedState(DataFeed.catalogue, loading: true);
      repo.setFeedState(DataFeed.bookings, loading: true);
      await tester.pump();
      expect(find.text('Loading your dashboard…'), findsOneWidget);
      expect(find.text('No upcoming reservations'), findsNothing);

      repo.setFeedState(DataFeed.catalogue);
      repo.setFeedState(DataFeed.bookings, error: 'Network error.');
      await tester.pump();
      expect(find.text('Could not load reservations'), findsOneWidget);

      repo.setFeedState(DataFeed.bookings);
      await tester.pump();
      expect(find.text('No upcoming reservations'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: repo,
              builder: (_, _) => FacilitiesScreen(repo: repo),
            ),
          ),
        ),
      );
      repo.setFeedState(DataFeed.catalogue, loading: true);
      await tester.pump();
      expect(find.text('Loading your facilities…'), findsOneWidget);
      expect(find.text('No facilities yet'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: repo,
              builder: (_, _) => ReservationsScreen(repo: repo, owner: true),
            ),
          ),
        ),
      );
      repo.setFeedState(DataFeed.bookings, loading: true);
      await tester.pump();
      expect(find.text('Loading reservations…'), findsOneWidget);
      expect(find.text('No reservations here'), findsNothing);
    },
  );

  testWidgets(
    'Admin accounts and fields separate loading, error, and empty states accurately',
    (tester) async {
      final repo = _ControlledLiveRepo();
      addTearDown(repo.dispose);
      repo.setSessionState(
        account: const Account(
          id: 'a1',
          name: 'Admin One',
          email: 'a@vertex.example',
          role: Role.admin,
          verified: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: repo,
              builder: (_, _) => AdminAccounts(repo: repo),
            ),
          ),
        ),
      );

      repo.setFeedState(DataFeed.accounts, loading: true);
      await tester.pump();
      expect(find.text('Loading registered accounts…'), findsOneWidget);
      expect(find.text('No restricted accounts'), findsNothing);

      repo.setFeedState(DataFeed.accounts, error: 'Read failed.');
      await tester.pump();
      expect(find.text('Could not load accounts'), findsOneWidget);

      repo.setFeedState(DataFeed.accounts);
      await tester.pump();
      expect(find.text('No accounts found'), findsOneWidget);
      expect(find.text('No restricted accounts'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: repo,
              builder: (_, _) => AdminFields(repo: repo),
            ),
          ),
        ),
      );

      repo.setFeedState(DataFeed.catalogue, loading: true);
      await tester.pump();
      expect(find.text('Loading registered fields…'), findsOneWidget);
      expect(find.text('No eligible fields'), findsNothing);

      repo.setFeedState(DataFeed.catalogue);
      await tester.pump();
      expect(find.text('No registered fields yet'), findsOneWidget);
    },
  );

  testWidgets(
    'Notifications separates loading/empty and Profile handles blank name safely',
    (tester) async {
      final repo = _ControlledLiveRepo();
      addTearDown(repo.dispose);
      repo.setSessionState(
        account: const Account(
          id: 'p1',
          name: '   ',
          email: 'blank@vertex.example',
          role: Role.player,
          verified: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: Scaffold(body: ProfileScreen(repo: repo)),
        ),
      );
      await tester.pump();
      expect(find.text('?'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: vertexTheme(),
          home: NotificationsScreen(repo: repo),
        ),
      );
      repo.setFeedState(DataFeed.inbox, loading: true);
      await tester.pump();
      expect(find.text('Loading notifications…'), findsOneWidget);
      expect(find.text('You’re all caught up'), findsNothing);

      repo.setFeedState(DataFeed.inbox, error: 'Inbox unavailable.');
      await tester.pump();
      expect(find.text('Could not load notifications'), findsOneWidget);

      repo.setFeedState(DataFeed.inbox);
      await tester.pump();
      expect(find.text('You’re all caught up'), findsOneWidget);
    },
  );
}
