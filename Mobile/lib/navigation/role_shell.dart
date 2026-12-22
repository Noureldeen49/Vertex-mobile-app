import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../screens/admin.dart';
import '../screens/discover.dart';
import '../screens/owner.dart';
import '../screens/profile.dart';
import '../screens/reservations.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../widgets/common.dart';

class RoleShell extends StatefulWidget {
  const RoleShell({super.key, required this.repo, required this.role});
  final VertexRepository repo;
  final Role role;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  int index = 0;
  void select(int value) => setState(() => index = value);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repo,
    builder: (context, _) {
      final repo = widget.repo;
      if (repo.account?.role != widget.role) return const SizedBox.shrink();
      final destinations = switch (widget.role) {
        Role.player => const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Discover',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
        Role.owner => const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.stadium_outlined),
            label: 'Facilities',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
        Role.admin => const [
          NavigationDestination(
            icon: Icon(Icons.group_outlined),
            label: 'Accounts',
          ),
          NavigationDestination(
            icon: Icon(Icons.stadium_outlined),
            label: 'Fields',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      };
      final pages = switch (widget.role) {
        Role.player => [
          DiscoverScreen(repo: repo),
          ReservationsScreen(
            repo: repo,
            owner: false,
            discover: () => select(0),
          ),
          FavoritesScreen(repo: repo, discover: () => select(0)),
          ProfileScreen(repo: repo),
        ],
        Role.owner => [
          OwnerDashboard(
            repo: repo,
            manage: () => select(1),
            bookings: () => select(2),
          ),
          FacilitiesScreen(repo: repo),
          ReservationsScreen(repo: repo, owner: true),
          ProfileScreen(repo: repo),
        ],
        Role.admin => [
          AdminAccounts(repo: repo),
          AdminFields(repo: repo),
          ProfileScreen(repo: repo),
        ],
      };
      return Scaffold(
        appBar: AppBar(
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Brand(),
          ),
          actions: [
            if (widget.role != Role.player &&
                MediaQuery.sizeOf(context).width >= 460)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Tag(
                  widget.role == Role.owner ? 'Field owner' : 'Admin',
                  color: white,
                  foreground: muted,
                ),
              ),
            IconButton(
              tooltip: 'Notifications',
              onPressed: () =>
                  openPage<void>(context, NotificationsScreen(repo: repo)),
              icon: Badge(
                isLabelVisible: repo.notices.any((notice) => !notice.read),
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              if (repo case final LiveVertexSession session)
                if (session.recordsMessage case final text?)
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(text),
                    trailing: TextButton(
                      onPressed: () =>
                          runAction(context, session.retryConnection),
                      child: const Text('Retry'),
                    ),
                  ),
              Expanded(
                child: IndexedStack(index: index, children: pages),
              ),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          destinations: destinations,
          onDestinationSelected: select,
        ),
      );
    },
  );
}
