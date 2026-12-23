import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import '../widgets/common.dart';
import '../widgets/field_card.dart';

bool _eligible(SportsField field, List<Rating> reviews) =>
    field.status != FieldStatus.removed &&
    fieldRatingCount(field, reviews) >= 10 &&
    fieldAverage(field, reviews)! < 2;

String _summary(SportsField field, List<Rating> reviews) =>
    fieldRatingCount(field, reviews) == 0
    ? 'No ratings'
    : '${fieldAverage(field, reviews)!.toStringAsFixed(1)} / 5 · ${fieldRatingCount(field, reviews)} ratings';

String _statusLabel(Account user) => user.banned
    ? 'Banned'
    : user.verified
    ? 'Active'
    : 'Awaiting verification';

String _fieldStatusLabel(FieldStatus status) => switch (status) {
  FieldStatus.active => 'Active',
  FieldStatus.inactive => 'Inactive',
  FieldStatus.removed => 'Removed',
};

Future<String?> _askModerationReason(
  BuildContext context, {
  required String title,
  required String body,
  required String actionLabel,
  required String hint,
  bool destructive = true,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ModerationReasonDialog(
    title: title,
    body: body,
    actionLabel: actionLabel,
    hint: hint,
    destructive: destructive,
  ),
);

class _ModerationReasonDialog extends StatefulWidget {
  const _ModerationReasonDialog({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.hint,
    required this.destructive,
  });

  final String title, body, actionLabel, hint;
  final bool destructive;

  @override
  State<_ModerationReasonDialog> createState() =>
      _ModerationReasonDialogState();
}

class _ModerationReasonDialogState extends State<_ModerationReasonDialog> {
  final form = GlobalKey<FormState>();
  final reason = TextEditingController();

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.body),
            const SizedBox(height: 14),
            TextFormField(
              controller: reason,
              maxLines: 3,
              maxLength: 280,
              decoration: InputDecoration(
                labelText: 'Moderation reason',
                hintText: widget.hint,
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a reason for this action'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(
        style: widget.destructive
            ? FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB42318),
                foregroundColor: white,
              )
            : null,
        onPressed: () {
          if (!form.currentState!.validate()) return;
          Navigator.pop(context, reason.text.trim());
        },
        child: Text(widget.actionLabel),
      ),
    ],
  );
}

class AdminDashboard extends StatelessWidget {
  const AdminDashboard({
    super.key,
    required this.repo,
    required this.openUsers,
    required this.openFields,
  });

  final VertexRepository repo;
  final VoidCallback openUsers, openFields;

  @override
  Widget build(BuildContext context) {
    final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
    final accountsLoading = live?.isLoading(DataFeed.accounts) ?? false;
    final catalogueLoading = live?.isLoading(DataFeed.catalogue) ?? false;
    final accountsError = live?.feedError(DataFeed.accounts);
    final catalogueError = live?.feedError(DataFeed.catalogue);

    final accounts = repo.accounts;
    final fields = repo.registeredFields;
    final players = accounts.where((u) => u.role == Role.player).length;
    final owners = accounts.where((u) => u.role == Role.owner).length;
    final banned = accounts.where((u) => u.banned).length;
    final admins = accounts.where((u) => u.role == Role.admin).length;
    final eligible = fields
        .where((f) => _eligible(f, repo.ratings(f.id)))
        .length;
    final recentEvents = repo.moderationHistory().take(5).toList();

    final metrics = <_AdminStat>[
      _AdminStat(
        'Registered users',
        accounts.length,
        Icons.group_outlined,
        onTap: openUsers,
      ),
      _AdminStat(
        'Players',
        players,
        Icons.sports_soccer_outlined,
        onTap: openUsers,
      ),
      _AdminStat(
        'Field owners',
        owners,
        Icons.storefront_outlined,
        onTap: openUsers,
      ),
      _AdminStat(
        'Banned accounts',
        banned,
        Icons.block_outlined,
        alert: banned > 0,
        onTap: openUsers,
      ),
      _AdminStat(
        'Administrators',
        admins,
        Icons.admin_panel_settings_outlined,
        onTap: openUsers,
      ),
      _AdminStat(
        'Registered fields',
        fields.length,
        Icons.stadium_outlined,
        onTap: openFields,
      ),
      _AdminStat(
        'Eligible for removal',
        eligible,
        Icons.report_problem_outlined,
        alert: eligible > 0,
        onTap: openFields,
      ),
    ];

    return PageBody(
      children: [
        const SectionHeading('Dashboard'),
        const SizedBox(height: 14),
        if (accountsLoading && catalogueLoading)
          const LoadingState(label: 'Loading platform statistics…')
        else ...[
          if (accountsError != null || catalogueError != null) ...[
            EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Some statistics could not load',
              body: accountsError ?? catalogueError!,
            ),
            const SizedBox(height: 14),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 900
                  ? 4
                  : constraints.maxWidth >= 600
                  ? 3
                  : 2;
              const spacing = 12.0;
              final tileWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final stat in metrics)
                    SizedBox(
                      width: tileWidth,
                      child: _AdminMetricCard(stat: stat),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: openUsers,
                icon: const Icon(Icons.group_outlined),
                label: const Text('Manage users'),
              ),
              OutlinedButton.icon(
                onPressed: openFields,
                icon: const Icon(Icons.stadium_outlined),
                label: const Text('Manage fields'),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionHeading('Recent moderation activity'),
          const SizedBox(height: 10),
          if (recentEvents.isEmpty)
            const EmptyState(
              icon: Icons.history_outlined,
              title: 'No moderation actions yet',
              body: 'Account bans, restorations, and field removals will appear here.',
            )
          else
            for (final event in recentEvents) ...[
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: context.vxSoftGreen,
                    foregroundColor: context.vxAccent,
                    child: Icon(
                      event.targetType == 'field'
                          ? Icons.stadium_outlined
                          : Icons.shield_outlined,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    event.actionLabel,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${event.reason}\n${dateLabel(event.createdAt)} · ${timeLabel(event.createdAt)}',
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ],
    );
  }
}

class _AdminStat {
  const _AdminStat(
    this.label,
    this.value,
    this.icon, {
    this.alert = false,
    this.onTap,
  });
  final String label;
  final int value;
  final IconData icon;
  final bool alert;
  final VoidCallback? onTap;
}

class _AdminMetricCard extends StatelessWidget {
  const _AdminMetricCard({required this.stat});
  final _AdminStat stat;

  @override
  Widget build(BuildContext context) {
    final accent = stat.alert ? context.vxError : context.vxAccent;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: stat.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: stat.alert
                          ? context.vxError.withValues(alpha: 0.14)
                          : context.vxSoftGreen,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(stat.icon, size: 18, color: accent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${stat.value}',
                        style: Theme.of(context).textTheme.headlineMedium!
                            .copyWith(
                              color: context.vxHeading,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                            ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                stat.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.vxMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _AccountStatusFilter { all, active, unverified, banned }

class AdminAccounts extends StatefulWidget {
  const AdminAccounts({super.key, required this.repo});
  final VertexRepository repo;

  @override
  State<AdminAccounts> createState() => _AdminAccountsState();
}

class _AdminAccountsState extends State<AdminAccounts> {
  final search = TextEditingController();
  Role? roleFilter;
  _AccountStatusFilter statusFilter = _AccountStatusFilter.all;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
    final loading = live?.isLoading(DataFeed.accounts) ?? false;
    final error = live?.feedError(DataFeed.accounts);
    final accounts = repo.accounts;
    final q = search.text.trim().toLowerCase();
    final shown = accounts.where((user) {
      if (q.isNotEmpty &&
          !user.name.toLowerCase().contains(q) &&
          !user.email.toLowerCase().contains(q)) {
        return false;
      }
      if (roleFilter != null && user.role != roleFilter) return false;
      return switch (statusFilter) {
        _AccountStatusFilter.all => true,
        _AccountStatusFilter.active => !user.banned && user.verified,
        _AccountStatusFilter.unverified => !user.banned && !user.verified,
        _AccountStatusFilter.banned => user.banned,
      };
    }).toList();

    return PageBody(
      children: [
        SectionHeading(
          'Registered accounts',
          caption: loading
              ? 'Loading…'
              : '${accounts.length} accounts · ${accounts.where((user) => user.banned).length} banned',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search by name or email',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () => setState(search.clear),
                    icon: const Icon(Icons.clear),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('All roles'),
              selected: roleFilter == null,
              onSelected: (_) => setState(() => roleFilter = null),
            ),
            for (final role in Role.values)
              ChoiceChip(
                label: Text(role.label),
                selected: roleFilter == role,
                onSelected: (_) =>
                    setState(() => roleFilter = roleFilter == role ? null : role),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('All statuses'),
              selected: statusFilter == _AccountStatusFilter.all,
              onSelected: (_) =>
                  setState(() => statusFilter = _AccountStatusFilter.all),
            ),
            ChoiceChip(
              label: const Text('Active'),
              selected: statusFilter == _AccountStatusFilter.active,
              onSelected: (_) =>
                  setState(() => statusFilter = _AccountStatusFilter.active),
            ),
            ChoiceChip(
              label: const Text('Unverified'),
              selected: statusFilter == _AccountStatusFilter.unverified,
              onSelected: (_) => setState(
                () => statusFilter = _AccountStatusFilter.unverified,
              ),
            ),
            ChoiceChip(
              label: const Text('Banned'),
              selected: statusFilter == _AccountStatusFilter.banned,
              onSelected: (_) =>
                  setState(() => statusFilter = _AccountStatusFilter.banned),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (loading && accounts.isEmpty)
          const LoadingState(label: 'Loading registered accounts…')
        else if (error != null && accounts.isEmpty)
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load accounts',
            body: error,
          )
        else if (shown.isEmpty)
          EmptyState(
            icon: Icons.people_outline,
            title: statusFilter == _AccountStatusFilter.banned
                ? 'No banned accounts'
                : 'No accounts found',
            body: 'Try adjusting your search or filter criteria.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 780) {
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Name')),
                        DataColumn(label: Text('Email')),
                        DataColumn(label: Text('Role')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Warnings')),
                        DataColumn(label: Text('Action')),
                      ],
                      rows: [
                        for (final user in shown)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  user.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(Text(user.email)),
                              DataCell(Text(user.role.label)),
                              DataCell(_UserStatusBadge(user: user)),
                              DataCell(
                                Text(
                                  user.role == Role.player
                                      ? '${user.warnings} / 3'
                                      : '—',
                                ),
                              ),
                              DataCell(
                                TextButton(
                                  onPressed: () => openPage<void>(
                                    context,
                                    _AdminAccountDetails(
                                      repo: repo,
                                      id: user.id,
                                    ),
                                  ),
                                  child: const Text('View'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final user in shown) ...[
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: user.banned
                              ? context.vxError.withValues(alpha: 0.14)
                              : context.vxSoftGreen,
                          foregroundColor: user.banned
                              ? context.vxError
                              : context.vxAccent,
                          child: const Icon(Icons.person_outline),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _UserStatusBadge(user: user),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${user.email}\n${user.role.label}${user.role == Role.player ? ' · ${user.warnings}/3 warnings' : ''}',
                          ),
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
            },
          ),
      ],
    );
  }
}

class _UserStatusBadge extends StatelessWidget {
  const _UserStatusBadge({required this.user});
  final Account user;

  @override
  Widget build(BuildContext context) {
    final bg = user.banned
        ? context.vxError.withValues(alpha: 0.16)
        : user.verified
        ? context.vxSoftGreen
        : context.vxSurfaceGreen;
    final fg = user.banned
        ? context.vxError
        : user.verified
        ? context.vxAccent
        : context.vxMuted;
    return Tag(_statusLabel(user), color: bg, foreground: fg);
  }
}

class _AdminAccountDetails extends StatefulWidget {
  const _AdminAccountDetails({required this.repo, required this.id});
  final VertexRepository repo;
  final String id;

  @override
  State<_AdminAccountDetails> createState() => _AdminAccountDetailsState();
}

class _AdminAccountDetailsState extends State<_AdminAccountDetails> {
  bool busy = false;

  Future<void> moderate(BuildContext context, Account user) async {
    if (busy) return;
    final banned = !user.banned;
    final text = banned ? 'Ban account' : 'Unban account';
    final body = banned
        ? (user.role == Role.owner
              ? 'Hide this owner’s listings and block new bookings. Existing reservations and history stay on record.'
              : 'Block access to the account. Existing reservations and history stay on record.')
        : (user.role == Role.owner
              ? 'Restore access and make eligible listings available again.'
              : 'Restore access and reset the late-cancellation warning count.');
    final reason = await _askModerationReason(
      context,
      title: '$text?',
      body: body,
      actionLabel: text,
      hint: banned
          ? 'Explain why this account is being restricted'
          : 'Explain why access is being restored',
      destructive: banned,
    );
    if (reason == null || !context.mounted) return;
    setState(() => busy = true);
    try {
      await runAction(
        context,
        () => widget.repo.setBan(user.id, banned, reason: reason),
        banned ? 'Account restricted.' : 'Account restored.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repo,
    builder: (context, _) {
      if (widget.repo.account == null) return const SizedBox.shrink();
      final user = widget.repo.accounts
          .where((item) => item.id == widget.id)
          .firstOrNull;
      if (user == null) {
        return const SubPage(
          title: 'Account details',
          children: [
            EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Account unavailable',
              body: 'Return to Users to refresh the list.',
            ),
          ],
        );
      }
      final history = widget.repo.moderationHistory(targetId: user.id);
      return SubPage(
        title: 'User details',
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: user.banned
                        ? context.vxError.withValues(alpha: 0.14)
                        : context.vxSoftGreen,
                    foregroundColor: user.banned
                        ? context.vxError
                        : context.vxAccent,
                    child: const Icon(Icons.person_outline, size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.email,
                          style: TextStyle(color: context.vxMuted),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Tag(user.role.label),
                            _UserStatusBadge(user: user),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: const Text('Phone number'),
                  subtitle: Text(
                    user.phone.isEmpty ? 'Not provided' : user.phone,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Email verification'),
                  subtitle: Text(
                    user.verified ? 'Verified' : 'Awaiting verification',
                  ),
                ),
                if (user.role == Role.player) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: const Text('Late cancellation warnings'),
                    subtitle: Text('${user.warnings} of 3'),
                  ),
                ],
                if (user.banned && user.restrictionReason.isNotEmpty) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.gavel_outlined, color: context.vxError),
                    title: const Text('Active restriction reason'),
                    subtitle: Text(
                      '${user.restrictionReason}${user.restrictedAt == null ? '' : '\n${dateLabel(user.restrictedAt!)} · ${timeLabel(user.restrictedAt!)}'}',
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (user.role != Role.admin)
            FilledButton.icon(
              style: user.banned
                  ? null
                  : FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFB42318),
                      foregroundColor: white,
                    ),
              onPressed: busy ? null : () => moderate(context, user),
              icon: Icon(
                user.banned ? Icons.restore_outlined : Icons.block_outlined,
              ),
              label: Text(user.banned ? 'Unban account' : 'Ban account'),
            ),
          const SizedBox(height: 22),
          const SectionHeading('Moderation history'),
          const SizedBox(height: 8),
          if (history.isEmpty)
            const EmptyState(
              icon: Icons.history_outlined,
              title: 'No moderation history',
              body: 'Restrictions and restorations for this account will appear here.',
            )
          else
            for (final event in history) ...[
              Card(
                child: ListTile(
                  leading: Icon(
                    event.action == 'unban'
                        ? Icons.restore_outlined
                        : Icons.gavel_outlined,
                    color: event.action == 'unban'
                        ? context.vxAccent
                        : context.vxError,
                  ),
                  title: Text(
                    event.actionLabel,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${event.reason}\n${dateLabel(event.createdAt)} · ${timeLabel(event.createdAt)}',
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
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
  final search = TextEditingController();
  FieldStatus? statusFilter;
  bool eligibleOnly = false;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
    final loading = live?.isLoading(DataFeed.catalogue) ?? false;
    final error = live?.feedError(DataFeed.catalogue);
    final fields = repo.registeredFields;
    final q = search.text.trim().toLowerCase();
    final shown = fields.where((field) {
      final venueName = repo.facility(field.facilityId).name;
      if (q.isNotEmpty &&
          !field.name.toLowerCase().contains(q) &&
          !venueName.toLowerCase().contains(q)) {
        return false;
      }
      if (statusFilter != null && field.status != statusFilter) return false;
      if (eligibleOnly && !_eligible(field, repo.ratings(field.id))) {
        return false;
      }
      return true;
    }).toList();

    return PageBody(
      children: [
        SectionHeading(
          'Fields and ratings',
          caption: loading
              ? 'Loading…'
              : '${fields.length} registered fields',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search by field or facility name',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () => setState(search.clear),
                    icon: const Icon(Icons.clear),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('All statuses'),
              selected: statusFilter == null,
              onSelected: (_) => setState(() => statusFilter = null),
            ),
            for (final status in FieldStatus.values)
              ChoiceChip(
                label: Text(_fieldStatusLabel(status)),
                selected: statusFilter == status,
                onSelected: (_) => setState(
                  () => statusFilter = statusFilter == status ? null : status,
                ),
              ),
            FilterChip(
              label: const Text('Eligible for removal'),
              selected: eligibleOnly,
              onSelected: (value) => setState(() => eligibleOnly = value),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (loading && fields.isEmpty)
          const LoadingState(label: 'Loading registered fields…')
        else if (error != null && fields.isEmpty)
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load fields',
            body: error,
          )
        else if (shown.isEmpty)
          EmptyState(
            icon: Icons.verified_outlined,
            title: eligibleOnly
                ? 'No eligible fields'
                : 'No registered fields yet',
            body: 'Removal requires at least 10 completed-reservation ratings and an average below 2.0.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 820) {
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Field')),
                        DataColumn(label: Text('Facility')),
                        DataColumn(label: Text('Rating')),
                        DataColumn(label: Text('Count')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Eligibility')),
                        DataColumn(label: Text('Action')),
                      ],
                      rows: [
                        for (final field in shown)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  field.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(repo.facility(field.facilityId).name),
                              ),
                              DataCell(
                                Text(
                                  fieldRatingCount(
                                            field,
                                            repo.ratings(field.id),
                                          ) ==
                                          0
                                      ? '—'
                                      : fieldAverage(
                                          field,
                                          repo.ratings(field.id),
                                        )!.toStringAsFixed(1),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '${fieldRatingCount(field, repo.ratings(field.id))}',
                                ),
                              ),
                              DataCell(
                                Tag(
                                  _fieldStatusLabel(field.status),
                                  color: field.status == FieldStatus.removed
                                      ? context.vxError.withValues(alpha: 0.16)
                                      : context.vxSoftGreen,
                                  foreground:
                                      field.status == FieldStatus.removed
                                      ? context.vxError
                                      : context.vxAccent,
                                ),
                              ),
                              DataCell(
                                _EligibilityTag(
                                  field: field,
                                  reviews: repo.ratings(field.id),
                                ),
                              ),
                              DataCell(
                                TextButton(
                                  onPressed: () {
                                    if (repo case final LiveVertexSession s) {
                                      s.watchReviews(field.id);
                                    }
                                    openPage<void>(
                                      context,
                                      _ModerateField(repo: repo, id: field.id),
                                    );
                                  },
                                  child: const Text('View field details'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final field in shown) ...[
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 56,
                            height: 56,
                            child: VenueImage(
                              photo: field.photos.firstOrNull,
                              sport: field.sport,
                              fit: BoxFit.contain,
                              backgroundColor: deepGreen,
                            ),
                          ),
                        ),
                        title: Text(
                          field.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${repo.facility(field.facilityId).name}\n${_summary(field, repo.ratings(field.id))}',
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Tag(_fieldStatusLabel(field.status)),
                                  _EligibilityTag(
                                    field: field,
                                    reviews: repo.ratings(field.id),
                                  ),
                                ],
                              ),
                            ],
                          ),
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
            },
          ),
      ],
    );
  }
}

class _EligibilityTag extends StatelessWidget {
  const _EligibilityTag({required this.field, required this.reviews});
  final SportsField field;
  final List<Rating> reviews;

  @override
  Widget build(BuildContext context) {
    if (field.status == FieldStatus.removed) {
      return Tag(
        'Removed',
        color: context.vxError.withValues(alpha: 0.16),
        foreground: context.vxError,
      );
    }
    final ok = _eligible(field, reviews);
    return Tag(
      ok ? 'Eligible' : 'Not eligible',
      color: ok
          ? context.vxError.withValues(alpha: 0.16)
          : context.vxSurfaceGreen,
      foreground: ok ? context.vxError : context.vxMuted,
    );
  }
}

class _ModerateField extends StatefulWidget {
  const _ModerateField({required this.repo, required this.id});
  final VertexRepository repo;
  final String id;

  @override
  State<_ModerateField> createState() => _ModerateFieldState();
}

class _ModerateFieldState extends State<_ModerateField> {
  bool busy = false;

  Future<void> remove(BuildContext context) async {
    if (busy) return;
    final reason = await _askModerationReason(
      context,
      title: 'Remove field?',
      body: 'The listing will be unavailable to players. Existing reservations and historical records are retained.',
      actionLabel: 'Remove field',
      hint: 'Summarize the quality/rating reason for removing this field',
    );
    if (reason == null || !context.mounted) return;
    setState(() => busy = true);
    try {
      await runAction(
        context,
        () => widget.repo.removeField(widget.id, reason: reason),
        'Field removed.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repo,
    builder: (context, _) {
      if (widget.repo.account == null) return const SizedBox.shrink();
      final SportsField field;
      final Facility venue;
      try {
        field = widget.repo.field(widget.id);
        venue = widget.repo.facility(field.facilityId);
      } on VertexException {
        return const SubPage(
          title: 'Field moderation',
          children: [
            EmptyState(
              icon: Icons.sports_soccer,
              title: 'Field unavailable',
              body: 'Return to Fields to refresh the list.',
            ),
          ],
        );
      }
      final owner = widget.repo.accounts
          .where((item) => item.id == venue.ownerId)
          .firstOrNull;
      final reviews = widget.repo.ratings(widget.id);
      final count = fieldRatingCount(field, reviews);
      final avg = fieldAverage(field, reviews);
      final allowed = _eligible(field, reviews);
      final history = widget.repo.moderationHistory(targetId: widget.id);
      final textTheme = Theme.of(context).textTheme;

      return SubPage(
        title: 'Field moderation',
        maxWidth: 820,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: VenueImage(
                photo: field.photos.firstOrNull,
                sport: field.sport,
                fit: BoxFit.contain,
                backgroundColor: deepGreen,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Tag(field.sport.label, icon: sportIcon(field.sport)),
              if (field.sport == Sport.football && field.format != null)
                Tag(field.type, color: context.vxSurfaceGreen, foreground: context.vxHeading),
              Tag(_fieldStatusLabel(field.status)),
              _EligibilityTag(field: field, reviews: reviews),
            ],
          ),
          const SizedBox(height: 10),
          Text(field.name, style: textTheme.headlineMedium),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Facility information', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    '${venue.name} · ${venue.location}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(venue.address, style: TextStyle(color: context.vxMuted)),
                  const SizedBox(height: 4),
                  Text(
                    'Supported sports · ${venue.sports.map((sport) => sport.label).join(' · ')}',
                  ),
                  Text(
                    'Map location · ${venue.latitude.toStringAsFixed(6)}, ${venue.longitude.toStringAsFixed(6)}',
                    style: TextStyle(color: context.vxMuted),
                  ),
                  if (venue.amenities.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final item in venue.amenities)
                          Tag(item, icon: amenityIcon(item)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: context.vxSoftGreen,
                foregroundColor: context.vxAccent,
                child: const Icon(Icons.storefront_outlined),
              ),
              title: Text(
                owner?.name ?? 'Owner account',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                owner == null
                    ? 'Owner ID · ${venue.ownerId}'
                    : '${owner.email}\n${owner.phone.isEmpty ? 'No phone number' : owner.phone} · ${_statusLabel(owner)}',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.star_rounded,
                        color: context.vxAccent,
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          count == 0
                              ? 'No ratings yet'
                              : '${avg!.toStringAsFixed(1)} / 5 · $count valid ratings',
                          style: textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    allowed
                        ? 'Eligible for removal under SRS FR20 (at least 10 valid ratings with an average below 2.0).'
                        : field.status == FieldStatus.removed
                        ? 'This field has already been removed. Historical reservations and ratings remain intact.'
                        : 'Not yet eligible for removal: $count / 10 valid ratings recorded${avg == null ? '' : ' (average ${avg.toStringAsFixed(1)}, must be below 2.0)'}.',
                    style: TextStyle(color: context.vxMuted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Moderation actions', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (allowed)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFB42318),
                        foregroundColor: white,
                      ),
                      onPressed: busy ? null : () => remove(context),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Remove field'),
                    )
                  else
                    Text(
                      field.status == FieldStatus.removed
                          ? 'No further removal actions are available.'
                          : 'Field removal becomes available once the rating threshold is met.',
                      style: TextStyle(color: context.vxMuted),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Independent field suspension/restoration is not authorized in the approved SRS baseline and requires owner approval before enabling.',
                    style: TextStyle(color: context.vxMuted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
          if (reviews.isNotEmpty) ...[
            const SizedBox(height: 18),
            SectionHeading('Player reviews', caption: '$count valid ratings'),
            const SizedBox(height: 8),
            for (final review in reviews.where((r) => r.comment.isNotEmpty)) ...[
              Card(
                child: ListTile(
                  leading: Icon(Icons.star_rounded, color: context.vxAccent),
                  title: Text(
                    '${review.stars} / 5',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(review.comment),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (history.isNotEmpty) ...[
            const SizedBox(height: 18),
            const SectionHeading('Moderation history'),
            const SizedBox(height: 8),
            for (final event in history) ...[
              Card(
                child: ListTile(
                  leading: Icon(Icons.gavel_outlined, color: context.vxError),
                  title: Text(
                    event.actionLabel,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${event.reason}\n${dateLabel(event.createdAt)} · ${timeLabel(event.createdAt)}',
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      );
    },
  );
}
