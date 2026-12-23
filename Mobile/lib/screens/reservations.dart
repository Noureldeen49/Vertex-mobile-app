import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import '../widgets/common.dart';
import 'field_details.dart';

String bookingStatus(BookingStatus status) => switch (status) {
  BookingStatus.upcoming => 'Upcoming',
  BookingStatus.inProgress => 'In progress',
  BookingStatus.completed => 'Completed',
  BookingStatus.cancelled => 'Cancelled',
};

class ReservationsScreen extends StatefulWidget {
  const ReservationsScreen({
    super.key,
    required this.repo,
    required this.owner,
    this.discover,
  });
  final VertexRepository repo;
  final bool owner;
  final VoidCallback? discover;

  @override
  State<ReservationsScreen> createState() => _ReservationsScreenState();
}

class _ReservationsScreenState extends State<ReservationsScreen> {
  BookingStatus? selected = BookingStatus.upcoming;

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
    final loading = live?.isLoading(DataFeed.bookings) ?? false;
    final error = live?.feedError(DataFeed.bookings);
    final bookings = repo.reservations
        .where((b) => selected == null || b.status(repo.now) == selected)
        .toList();
    if (selected == BookingStatus.upcoming) {
      bookings.sort((a, b) => a.slot.start.compareTo(b.slot.start));
    }
    return PageBody(
      children: [
        SectionHeading(
          widget.owner ? 'Field reservations' : 'My bookings',
          caption: widget.owner
              ? 'View reservations across your facilities.'
              : 'Manage your upcoming games and view booking history.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [
            for (final status in <BookingStatus?>[
              BookingStatus.upcoming,
              BookingStatus.inProgress,
              BookingStatus.completed,
              BookingStatus.cancelled,
              null,
            ])
              ChoiceChip(
                label: Text(status == null ? 'All' : bookingStatus(status)),
                selected: selected == status,
                onSelected: (_) => setState(() => selected = status),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (loading && bookings.isEmpty)
          const LoadingState(label: 'Loading reservations…')
        else if (error != null && bookings.isEmpty)
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load reservations',
            body: error,
          )
        else if (bookings.isEmpty)
          EmptyState(
            icon: Icons.event_note_outlined,
            title: 'No reservations here',
            body: 'Reservations will appear here when they match this status.',
            action: widget.discover == null
                ? null
                : FilledButton(
                    onPressed: widget.discover,
                    child: const Text('Find a field'),
                  ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: bookings.length,
            itemBuilder: (context, index) {
              final b = bookings[index];
              FieldPhoto? photo;
              try {
                photo = repo.field(b.fieldId).photos.firstOrNull;
              } on VertexException {
                // Keep history available even when a listing is removed.
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: VenueImage(photo: photo, sport: b.sport),
                      ),
                    ),
                    title: Text(
                      b.fieldName,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${dateLabel(b.slot.start)} · ${timeLabel(b.slot.start)} - ${timeLabel(b.slot.end)}\n${durationLabel(b.duration)} · ${bookingStatus(b.status(repo.now))} · ${money(b.price)}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openPage<void>(
                      context,
                      ReservationDetails(
                        repo: repo,
                        id: b.id,
                        owner: widget.owner,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class ReservationDetails extends StatelessWidget {
  const ReservationDetails({
    super.key,
    required this.repo,
    required this.id,
    required this.owner,
  });
  final VertexRepository repo;
  final String id;
  final bool owner;

  Future<void> cancel(BuildContext context, Reservation booking) async {
    final late =
        !owner &&
        booking.slot.start.difference(repo.now) <= const Duration(hours: 24);
    final agreed = await confirmAction(
      context,
      'Cancel reservation?',
      owner
          ? 'Confirm you checked with the venue and the deposit is still unpaid after the deadline.'
          : late
          ? 'This cancellation is within 24 hours and adds a warning. Three warnings trigger an account restriction.'
          : 'The time will become available if the field schedule allows it.',
      owner ? 'Confirm unpaid cancellation' : 'Cancel reservation',
    );
    if (!agreed || !context.mounted) return;
    final remaining = booking.slot.start.difference(repo.now);
    if (!owner &&
        !late &&
        remaining > Duration.zero &&
        remaining <= const Duration(hours: 24)) {
      await cancel(context, booking);
      return;
    }
    try {
      await repo.cancel(id, unpaidOutsideVertex: owner);
      if (!context.mounted) return;
      if (repo.account case final user?) {
        message(
          context,
          late
              ? 'Reservation cancelled. Late cancellation warning ${user.warnings} of 3.'
              : 'Reservation cancelled.',
        );
      }
    } on VertexException catch (error) {
      if (context.mounted) message(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repo,
    builder: (context, _) {
      if (repo.account == null) return const SizedBox.shrink();
      final b = repo.reservations.where((value) => value.id == id).firstOrNull;
      if (b == null) {
        return const SubPage(
          title: 'Reservation details',
          children: [
            EmptyState(
              icon: Icons.event_busy,
              title: 'Reservation unavailable',
              body: 'Return to your reservations to refresh the list.',
            ),
          ],
        );
      }
      final status = b.status(repo.now);
      Account? customer;
      if (owner) {
        try {
          customer = repo.customerFor(b);
        } on VertexException {
          customer = null;
        }
      }
      final reschedulingOpen =
          !owner &&
          status == BookingStatus.upcoming &&
          b.slot.start.difference(repo.now) > const Duration(hours: 24);
      final fieldAvailable =
          reschedulingOpen &&
          repo
              .discover(const FieldFilter())
              .any(
                (field) =>
                    field.id == b.fieldId &&
                    field.price != null &&
                    field.schedule != null,
              );
      final canCancel =
          status == BookingStatus.upcoming &&
          (!owner || (b.deadline != null && repo.now.isAfter(b.deadline!)));
      return SubPage(
        title: 'Reservation ${b.id}',
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Tag(bookingStatus(status)),
          ),
          const SizedBox(height: 8),
          Text(b.fieldName, style: Theme.of(context).textTheme.headlineMedium),
          Text(b.location, style: TextStyle(color: context.vxMuted)),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: Text(dateLabel(b.slot.start)),
                  subtitle: Text(
                    '${timeLabel(b.slot.start)} – ${timeLabel(b.slot.end)} Egypt time\n${durationLabel(b.duration)}',
                  ),
                ),
                ListTile(
                  leading: Icon(sportIcon(b.sport)),
                  title: Text(
                    b.format == null
                        ? b.sport.label
                        : '${b.format}-a-side football',
                  ),
                  subtitle: Text('Agreed price · ${money(b.price)}'),
                ),
                if (customer != null)
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(customer.name),
                    subtitle: Text(
                      customer.phone.isEmpty
                          ? customer.email
                          : '${customer.email}\n${customer.phone}',
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          DepositTerms(deposit: b.deposit, deadline: b.deadline),
          const SizedBox(height: 12),
          if (fieldAvailable)
            FilledButton.icon(
              icon: const Icon(Icons.edit_calendar_outlined),
              onPressed: () => openPage<void>(
                context,
                FieldDetails(repo: repo, fieldId: b.fieldId, moving: b),
              ),
              label: const Text('Reschedule'),
            ),
          if (!owner && !fieldAvailable && status == BookingStatus.upcoming)
            Text(
              reschedulingOpen
                  ? 'This field is currently unavailable for rescheduling.'
                  : 'Rescheduling closes 24 hours before your original booking.',
              style: TextStyle(color: context.vxMuted),
            ),
          if (canCancel)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(
                onPressed: () => cancel(context, b),
                child: Text(
                  owner ? 'Cancel unpaid reservation' : 'Cancel reservation',
                ),
              ),
            ),
          if (!owner && status == BookingStatus.completed)
            if (repo.hasRating(b.id))
              const Align(
                alignment: Alignment.centerLeft,
                child: Tag('Rating submitted', icon: Icons.check),
              )
            else
              FilledButton.icon(
                onPressed: () => openPage<void>(
                  context,
                  _RatingScreen(repo: repo, booking: b),
                ),
                icon: const Icon(Icons.star_outline),
                label: const Text('Rate this field'),
              ),
        ],
      );
    },
  );
}

class _RatingScreen extends StatefulWidget {
  const _RatingScreen({required this.repo, required this.booking});
  final VertexRepository repo;
  final Reservation booking;

  @override
  State<_RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<_RatingScreen> {
  final comment = TextEditingController();
  int score = 0;
  bool busy = false;

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || score == 0) return;
    setState(() => busy = true);
    try {
      await runAction(context, () async {
        await widget.repo.rate(widget.booking.id, score, comment.text);
        if (mounted) Navigator.pop(context);
      }, 'Rating submitted.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Rate this field',
    maxWidth: 500,
    children: [
      SectionHeading(widget.booking.fieldName, caption: 'How was your game?'),
      const SizedBox(height: 12),
      Wrap(
        children: [
          for (var value = 1; value <= 5; value++)
            IconButton(
              color: context.vxAccent,
              tooltip: '$value ${value == 1 ? 'star' : 'stars'}',
              onPressed: () => setState(() => score = value),
              icon: Icon(
                value <= score ? Icons.star_rounded : Icons.star_border_rounded,
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
      TextField(
        controller: comment,
        maxLength: 280,
        maxLines: 3,
        decoration: const InputDecoration(labelText: 'Review (optional)'),
      ),
      const SizedBox(height: 10),
      FilledButton(
        onPressed: busy || score == 0 ? null : submit,
        child: Text(busy ? 'Submitting…' : 'Submit rating'),
      ),
    ],
  );
}
