import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../widgets/common.dart';
import '../widgets/field_card.dart';

class AdminAccounts extends StatefulWidget {
  const AdminAccounts({super.key, required this.repo});
  final VertexRepository repo;

  @override
  State<AdminAccounts> createState() => _AdminAccountsState();
}

class _AdminAccountsState extends State<AdminAccounts> {
  bool restricted = false;

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final accounts = repo.accounts;
    final shown = accounts.where((user) => !restricted || user.banned);
    return PageBody(
      children: [
        SectionHeading(
          'Registered accounts',
          caption:
              '${accounts.length} accounts · ${accounts.where((user) => user.banned).length} restricted',
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: const Text('Restricted only'),
            selected: restricted,
            onSelected: (value) => setState(() => restricted = value),
          ),
        ),
        const SizedBox(height: 10),
        if (shown.isEmpty)
          const EmptyState(
            icon: Icons.people_outline,
            title: 'No restricted accounts',
            body: 'Accounts that lose access will appear here.',
          )
        else
          for (final user in shown) ...[
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: softGreen,
                  foregroundColor: brandGreen,
                  child: Icon(Icons.person_outline),
                ),
                title: Text(
                  user.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${user.role.label} · ${user.banned
                      ? 'Restricted'
                      : user.verified
                      ? 'Active'
                      : 'Awaiting verification'}\n${user.email}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage<void>(
                  context,
                  _AdminAccountDetails(repo: repo, id: user.id),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _AdminAccountDetails extends StatelessWidget {
  const _AdminAccountDetails({required this.repo, required this.id});
  final VertexRepository repo;
  final String id;

  Future<void> moderate(BuildContext context, Account user) async {
    final banned = !user.banned;
    final text = banned ? 'Ban account' : 'Unban account';
    final ok = await confirmAction(
      context,
      '$text?',
      banned
          ? (user.role == Role.owner
                ? 'Hide this owner’s listings and block new bookings. Existing reservations and history stay on record.'
                : 'Block access to the account. Existing reservations and history stay on record.')
          : (user.role == Role.owner
                ? 'Restore access and make eligible listings available again.'
                : 'Restore access and reset the late-cancellation warning count.'),
      text,
    );
    if (ok && context.mounted) {
      runAction(
        context,
        () => repo.setBan(user.id, banned),
        banned ? 'Account restricted.' : 'Account restored.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repo,
    builder: (context, _) {
      if (repo.account == null) return const SizedBox.shrink();
      final user = repo.accounts.firstWhere((user) => user.id == id);
      return SubPage(
        title: 'Account details',
        children: [
          SectionHeading(
            user.name,
            caption: '${user.role.label} · ${user.email}',
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: Text(
                    user.banned
                        ? 'Restricted'
                        : user.verified
                        ? 'Active'
                        : 'Awaiting verification',
                  ),
                ),
                if (user.role == Role.player)
                  ListTile(
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: Text('${user.warnings} late cancellation warnings'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (user.role != Role.admin)
            FilledButton(
              onPressed: () => moderate(context, user),
              child: Text(user.banned ? 'Unban account' : 'Ban account'),
            ),
        ],
      );
    },
  );
}

class AdminFields extends StatefulWidget {
  const AdminFields({super.key, required this.repo});
  final VertexRepository repo;

  @override
  State<AdminFields> createState() => _AdminFieldsState();
}

class _AdminFieldsState extends State<AdminFields> {
  bool eligibleOnly = false;

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final fields = repo.registeredFields;
    final shown = fields.where(
      (field) => !eligibleOnly || _eligible(field, repo.ratings(field.id)),
    );
    return PageBody(
      children: [
        SectionHeading(
          'Fields and ratings',
          caption: '${fields.length} registered fields',
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: const Text('Eligible for removal'),
            selected: eligibleOnly,
            onSelected: (value) => setState(() => eligibleOnly = value),
          ),
        ),
        const SizedBox(height: 10),
        if (shown.isEmpty)
          const EmptyState(
            icon: Icons.verified_outlined,
            title: 'No eligible fields',
            body: 'Removal requires at least 10 completed-reservation ratings and an average below 2.0.',
          )
        else
          for (final field in shown) ...[
            Card(
              child: ListTile(
                leading: Icon(sportIcon(field.sport), color: brandGreen),
                title: Text(
                  field.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${repo.facility(field.facilityId).name}\n${_summary(field, repo.ratings(field.id))} · ${field.status.name}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  if (repo case final LiveVertexSession session) {
                    session.watchReviews(field.id);
                  }
                  openPage<void>(
                    context,
                    _ModerateField(repo: repo, id: field.id),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

bool _eligible(SportsField field, List<Rating> reviews) =>
    field.status != FieldStatus.removed &&
    fieldRatingCount(field, reviews) >= 10 &&
    fieldAverage(field, reviews)! < 2;

String _summary(SportsField field, List<Rating> reviews) =>
    fieldRatingCount(field, reviews) == 0
    ? 'No ratings'
    : '${fieldAverage(field, reviews)!.toStringAsFixed(1)} / 5 · ${fieldRatingCount(field, reviews)} ratings';

class _ModerateField extends StatelessWidget {
  const _ModerateField({required this.repo, required this.id});
  final VertexRepository repo;
  final String id;

  Future<void> remove(BuildContext context) async {
    final ok = await confirmAction(
      context,
      'Remove field?',
      'The listing will be unavailable to players. Existing reservations and historical records are retained.',
      'Remove field',
    );
    if (ok && context.mounted) {
      runAction(context, () => repo.removeField(id), 'Field removed.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repo,
    builder: (context, _) {
      if (repo.account == null) return const SizedBox.shrink();
      final field = repo.field(id);
      final venue = repo.facility(field.facilityId);
      final reviews = repo.ratings(id);
      final allowed = _eligible(field, reviews);
      return SubPage(
        title: 'Field moderation',
        children: [
          SectionHeading(
            field.name,
            caption: '${venue.name} · ${venue.location}',
          ),
          Text(venue.address),
          Text(
            'Supported sports · ${venue.sports.map((sport) => sport.label).join(' · ')}',
          ),
          if (venue.amenities.isNotEmpty)
            Text('Amenities · ${venue.amenities.join(' · ')}'),
          Text('Map location · ${venue.latitude}, ${venue.longitude}'),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.star_rounded, color: brandGreen),
              title: Text(_summary(field, reviews)),
              subtitle: Text('Listing status · ${field.status.name}'),
            ),
          ),
          const SizedBox(height: 12),
          if (allowed)
            FilledButton(
              onPressed: () => remove(context),
              child: const Text('Remove field'),
            )
          else if (field.status != FieldStatus.removed)
            const Text(
              'Removal requires at least 10 completed-reservation ratings and an average below 2.0.',
              style: TextStyle(color: muted),
            ),
          for (final review in reviews.where((r) => r.comment.isNotEmpty))
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: Text('${review.stars} / 5'),
              subtitle: Text(review.comment),
            ),
        ],
      );
    },
  );
}
