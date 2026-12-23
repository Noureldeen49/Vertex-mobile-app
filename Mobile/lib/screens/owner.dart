import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import '../widgets/common.dart';
import 'owner_editors.dart';
import 'reservations.dart';

class OwnerDashboard extends StatelessWidget {
  const OwnerDashboard({
    super.key,
    required this.repo,
    required this.manage,
    required this.bookings,
  });
  final VertexRepository repo;
  final VoidCallback manage, bookings;

  @override
  Widget build(BuildContext context) {
    final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
    final catalogueLoading = live?.isLoading(DataFeed.catalogue) ?? false;
    final bookingsLoading = live?.isLoading(DataFeed.bookings) ?? false;
    final bookingsError = live?.feedError(DataFeed.bookings);
    final reservations = repo.reservations;
    final upcoming =
        reservations
            .where((b) => b.status(repo.now) == BookingStatus.upcoming)
            .toList()
          ..sort((a, b) => a.slot.start.compareTo(b.slot.start));
    final facilitiesCount = repo.ownedFacilities.length;
    final activeFieldsCount = repo.ownedFields
        .where((f) => f.status == FieldStatus.active)
        .length;
    final completedCount = reservations
        .where((b) => b.status(repo.now) == BookingStatus.completed)
        .length;
    return PageBody(
      children: [
        const SectionHeading('Dashboard'),
        const SizedBox(height: 14),
        if (catalogueLoading && bookingsLoading)
          const LoadingState(label: 'Loading your dashboard…')
        else ...[
          Container(
            decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [deepGreen, Color(0xFF173629)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: brandGreen.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: deepGreen.withValues(alpha: 0.14),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: brandLime.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.insights_rounded,
                      color: brandLime,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Your booking activity',
                      style: Theme.of(context).textTheme.titleLarge!
                          .copyWith(color: white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Facilities',
                      value: facilitiesCount,
                      icon: Icons.stadium_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      label: 'Active fields',
                      value: activeFieldsCount,
                      icon: Icons.sports_soccer_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Upcoming bookings',
                      value: upcoming.length,
                      icon: Icons.event_available_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      label: 'Completed bookings',
                      value: completedCount,
                      icon: Icons.task_alt_rounded,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: manage,
              icon: const Icon(Icons.stadium_outlined),
              label: const Text('Manage facilities'),
            ),
            OutlinedButton.icon(
              onPressed: bookings,
              icon: const Icon(Icons.event_note_outlined),
              label: const Text('All reservations'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const SectionHeading('Next reservations'),
        const SizedBox(height: 10),
        if (bookingsLoading && upcoming.isEmpty)
          const LoadingState(label: 'Loading reservations…')
        else if (bookingsError != null && upcoming.isEmpty)
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load reservations',
            body: bookingsError,
          )
        else if (upcoming.isEmpty)
          const EmptyState(
            icon: Icons.event_available_outlined,
            title: 'No upcoming reservations',
            body: 'Confirmed games will appear here.',
          )
        else
          for (final b in upcoming.take(4)) ...[
            Card(
              child: ListTile(
                onTap: () => openPage<void>(
                  context,
                  ReservationDetails(repo: repo, id: b.id, owner: true),
                ),
                leading: Icon(sportIcon(b.sport), color: context.vxAccent),
                title: Text(b.fieldName),
                subtitle: Text(
                  '${dateLabel(b.slot.start)} · ${timeLabel(b.slot.start)} · ${b.id}',
                ),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: brandLime.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: brandLime),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '$value',
                    style: textTheme.headlineMedium!.copyWith(
                      color: brandLime,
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
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium!.copyWith(
              color: white.withValues(alpha: 0.92),
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class FacilitiesScreen extends StatelessWidget {
  const FacilitiesScreen({super.key, required this.repo});
  final VertexRepository repo;

  @override
  Widget build(BuildContext context) {
    final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
    final loading = live?.isLoading(DataFeed.catalogue) ?? false;
    final error = live?.feedError(DataFeed.catalogue);
    final venues = repo.ownedFacilities;
    return PageBody(
      children: [
        const SectionHeading(
          'Your facilities',
          caption: 'Manage venues, individual fields and weekly hours.',
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () =>
                openPage<void>(context, FacilityEditor(repo: repo)),
            icon: const Icon(Icons.add),
            label: const Text('Add facility'),
          ),
        ),
        const SizedBox(height: 12),
        if (loading && venues.isEmpty)
          const LoadingState(label: 'Loading your facilities…')
        else if (error != null && venues.isEmpty)
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load facilities',
            body: error,
          )
        else if (venues.isEmpty)
          const EmptyState(
            icon: Icons.stadium_outlined,
            title: 'No facilities yet',
            body: 'Register a venue before adding your first field.',
          )
        else
          for (final venue in venues) ...[
            Card(
              child: ListTile(
                leading: Icon(Icons.stadium_outlined, color: context.vxAccent),
                title: Text(
                  venue.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${venue.location}\n${venue.sports.map((sport) => sport.label).join(' · ')}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage<void>(
                  context,
                  _FacilityDetail(repo: repo, id: venue.id),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _FacilityDetail extends StatelessWidget {
  const _FacilityDetail({required this.repo, required this.id});
  final VertexRepository repo;
  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repo,
    builder: (context, _) {
      if (repo.account == null) return const SizedBox.shrink();
      final Facility venue;
      try {
        venue = repo.facility(id);
      } on VertexException {
        return const SubPage(
          title: 'Facility details',
          children: [
            EmptyState(
              icon: Icons.stadium_outlined,
              title: 'Facility unavailable',
              body: 'Return to Facilities to refresh your venues.',
            ),
          ],
        );
      }
      final fields = repo.ownedFields.where((f) => f.facilityId == id).toList();
      return SubPage(
        title: 'Facility details',
        children: [
          SectionHeading(
            venue.name,
            caption: '${venue.location} · ${venue.address}',
          ),
          const SizedBox(height: 10),
          Text(
            'Supported sports · ${venue.sports.map((sport) => sport.label).join(' · ')}',
          ),
          if (venue.amenities.isNotEmpty)
            Text(
              venue.amenities.join(' · '),
              style: TextStyle(color: context.vxMuted),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => openPage<void>(
                  context,
                  FacilityEditor(repo: repo, facility: venue),
                ),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit facility'),
              ),
              FilledButton.icon(
                onPressed: () => openPage<void>(
                  context,
                  FieldEditor(repo: repo, facility: venue),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add field'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SectionHeading('Fields'),
          const SizedBox(height: 8),
          if (fields.isEmpty)
            const EmptyState(
              icon: Icons.sports_soccer,
              title: 'No fields yet',
              body: 'Add a field for a sport supported at this facility.',
            )
          else
            for (final f in fields) ...[
              Card(
                child: ListTile(
                  leading: Icon(sportIcon(f.sport), color: context.vxAccent),
                  title: Text(
                    f.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${f.type} · ${f.status.name} · ${f.price == null ? 'Price pending' : money(f.price!)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openPage<void>(
                    context,
                    _OwnerField(repo: repo, id: f.id),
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

class _OwnerField extends StatelessWidget {
  const _OwnerField({required this.repo, required this.id});
  final VertexRepository repo;
  final String id;

  Future<void> deactivate(BuildContext context) async {
    final accepted = await confirmAction(
      context,
      'Deactivate field?',
      'The field will stop accepting new reservations. Confirmed games and booking history stay available.',
      'Deactivate field',
    );
    if (accepted && context.mounted) {
      runAction(context, () => repo.deactivate(id), 'Field deactivated.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repo,
    builder: (context, _) {
      if (repo.account == null) return const SizedBox.shrink();
      final SportsField f;
      final Facility venue;
      try {
        f = repo.field(id);
        venue = repo.facility(f.facilityId);
      } on VertexException {
        return const SubPage(
          title: 'Manage field',
          children: [
            EmptyState(
              icon: Icons.sports_soccer,
              title: 'Field unavailable',
              body: 'Return to Facilities to refresh your listings.',
            ),
          ],
        );
      }
      return SubPage(
        title: 'Manage field',
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AspectRatio(
              aspectRatio: 2.2,
              child: VenueImage(photo: f.photos.firstOrNull, sport: f.sport),
            ),
          ),
          const SizedBox(height: 12),
          SectionHeading(f.name, caption: '${f.type} · ${f.status.name}'),
          const SizedBox(height: 8),
          Text(
            f.price == null ? 'Price pending' : '${money(f.price!)} per slot',
          ),
          Text(
            f.schedule == null
                ? 'Schedule pending'
                : '${f.schedule!.hours.length} scheduled days · ${f.schedule!.minutes}-minute slots',
          ),
          if (f.rules.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(f.rules),
            ),
          const SizedBox(height: 10),
          DepositTerms(deposit: f.deposit),
          const SizedBox(height: 14),
          if (f.status != FieldStatus.removed)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => openPage<void>(
                    context,
                    FieldEditor(repo: repo, facility: venue, field: f),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit field'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      openPage<void>(context, _SlotBlocks(repo: repo, id: id)),
                  icon: const Icon(Icons.event_busy_outlined),
                  label: const Text('Block or unblock slots'),
                ),
                if (f.status == FieldStatus.active)
                  OutlinedButton(
                    onPressed: () => deactivate(context),
                    child: const Text('Deactivate field'),
                  ),
              ],
            ),
        ],
      );
    },
  );
}

class _SlotBlocks extends StatefulWidget {
  const _SlotBlocks({required this.repo, required this.id});
  final VertexRepository repo;
  final String id;

  @override
  State<_SlotBlocks> createState() => _SlotBlocksState();
}

class _SlotBlocksState extends State<_SlotBlocks> {
  late final today = cairoDay(inCairo(widget.repo.now));
  late DateTime day = today;

  Future<void> chooseDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: today,
      lastDate: lastCalendarDate,
    );
    if (mounted && value != null) {
      final date = cairoDay(value);
      if (widget.repo case final LiveVertexSession session) {
        session.watchAvailability(date);
      }
      setState(() => day = date);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repo,
    builder: (context, _) {
      final repo = widget.repo;
      if (repo.account == null) return const SizedBox.shrink();
      final SportsField listing;
      try {
        listing = repo.field(widget.id);
      } on VertexException {
        return const SubPage(
          title: 'Manage time slots',
          children: [
            EmptyState(
              icon: Icons.event_busy_outlined,
              title: 'Field unavailable',
              body: 'Return to Facilities to refresh your listings.',
            ),
          ],
        );
      }
      final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
      final loading = live?.availabilityLoading(day) ?? false;
      final failure = live?.availabilityError(day, fieldId: widget.id);
      final open = repo.slots(widget.id, day);
      final blocked = repo
          .blocked(widget.id)
          .where((slot) => cairoDay(inCairo(slot.start)) == day)
          .toList();
      return SubPage(
        title: 'Manage time slots',
        children: [
          SectionHeading(listing.name, caption: 'Egypt local time'),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: chooseDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(dateLabel(day)),
          ),
          const SizedBox(height: 12),
          if (loading)
            const LoadingState(label: 'Loading time slots…')
          else if (failure != null)
            EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load time slots',
              body: failure,
              action: OutlinedButton(
                onPressed: () => live?.retryAvailability(day),
                child: const Text('Retry availability'),
              ),
            )
          else if (open.isEmpty && blocked.isEmpty)
            const EmptyState(
              icon: Icons.event_busy_outlined,
              title: 'No editable slots',
              body: 'Choose another date or configure weekly hours in Edit field.',
            ),
          if (open.isNotEmpty) const SectionHeading('Available to block'),
          for (final slot in open)
            ListTile(
              title: Text('${timeLabel(slot.start)} – ${timeLabel(slot.end)}'),
              trailing: TextButton(
                onPressed: () => runAction(
                  context,
                  () => repo.setBlocked(widget.id, slot, true),
                  'Slot blocked.',
                ),
                child: const Text('Block'),
              ),
            ),
          if (blocked.isNotEmpty) const SectionHeading('Blocked slots'),
          for (final slot in blocked)
            ListTile(
              title: Text('${timeLabel(slot.start)} – ${timeLabel(slot.end)}'),
              trailing: TextButton(
                onPressed: () => runAction(
                  context,
                  () => repo.setBlocked(widget.id, slot, false),
                  'Slot unblocked.',
                ),
                child: const Text('Unblock'),
              ),
            ),
        ],
      );
    },
  );
}
