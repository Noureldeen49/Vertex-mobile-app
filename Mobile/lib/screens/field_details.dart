import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/vertex_models.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import '../widgets/common.dart';
import '../widgets/field_card.dart';

class FieldDetails extends StatefulWidget {
  const FieldDetails({
    super.key,
    required this.repo,
    required this.fieldId,
    this.moving,
    this.initialDate,
    this.initialMinute,
  });
  final VertexRepository repo;
  final String fieldId;
  final Reservation? moving;
  final DateTime? initialDate;
  final int? initialMinute;

  @override
  State<FieldDetails> createState() => _FieldDetailsState();
}

class _FieldDetailsState extends State<FieldDetails> {
  late final today = cairoDay(inCairo(widget.repo.now));
  late DateTime day = widget.initialDate ?? today;
  late int? minute = widget.initialMinute;
  Slot? selected;
  int slotCount = 1;
  bool busy = false;
  int photo = 0;
  final bookingKey = GlobalKey();
  final gallery = PageController();

  @override
  void initState() {
    super.initState();
    if (widget.repo case final LiveVertexSession session) {
      session.watchAvailability(day);
      session.watchReviews(widget.fieldId);
    }
  }

  @override
  void dispose() {
    gallery.dispose();
    super.dispose();
  }

  void showPhoto(int index) => gallery.animateToPage(
    index,
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
  );

  Future<void> chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: today,
      lastDate: lastCalendarDate,
    );
    if (date != null && mounted) selectDay(cairoDay(date));
  }

  void selectDay(DateTime value) {
    if (widget.repo case final LiveVertexSession session) {
      session.watchAvailability(value);
    }
    setState(() {
      day = value;
      minute = null;
      selected = null;
      slotCount = 1;
    });
  }

  Future<void> submit(Slot slot) async {
    setState(() => busy = true);
    try {
      final repo = widget.repo;
      final moving = widget.moving;
      final result = moving == null
          ? await repo.book(widget.fieldId, slot)
          : await repo.reschedule(moving.id, slot);
      if (!mounted) return;
      await Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              BookingConfirmed(booking: result, moved: moving != null),
        ),
      );
    } on VertexException catch (e) {
      if (mounted) {
        setState(() => selected = null);
        message(context, e.message);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> directions(Facility facility) async {
    final destination = facility.directions;
    if (destination == null) {
      message(
        context,
        'No verified map location is available. Use the full address.',
      );
      return;
    }
    try {
      if (await launchUrl(destination, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // The location remains visible if opening the external application fails.
    }
    if (mounted) {
      message(
        context,
        'Could not open directions. Use the address shown above.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repo,
    builder: (context, _) {
      final repo = widget.repo;
      if (repo.account?.role != Role.player) return const SizedBox.shrink();
      final SportsField field;
      final Facility venue;
      try {
        field = repo.field(widget.fieldId);
        venue = repo.facility(field.facilityId);
      } on VertexException {
        return const SubPage(
          title: 'Field details',
          children: [
            EmptyState(
              icon: Icons.event_busy,
              title: 'Field unavailable',
              body: 'Return to Discover to view current listings.',
            ),
          ],
        );
      }
      final ratings = repo.ratings(field.id);
      final average = fieldAverage(field, ratings);
      final ratingCount = fieldRatingCount(field, ratings);
      final moving = widget.moving;
      final deposit = moving == null ? field.deposit : moving.deposit;
      final stored = repo.isFavorite(field.id);
      final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
      final loading = live?.availabilityLoading(day) ?? false;
      final failure = live?.availabilityError(day, fieldId: field.id);
      final slots = repo.slots(field.id, day, moving: moving?.id);
      final options = [
        for (final slot in slots)
          if (minute == null ||
              inCairo(slot.start).hour * 60 + inCairo(slot.start).minute ==
                  minute)
            if (moving == null)
              slot
            else
              for (final interval in consecutiveIntervals(slots, slot.start))
                if (interval.end.difference(interval.start) ==
                        moving.duration &&
                    !moving.slot.matches(interval))
                  interval,
      ];
      final picked = selected;
      final durations = picked == null || moving != null
          ? const <Slot>[]
          : consecutiveIntervals(slots, picked.start).toList();
      final chosen = moving != null
          ? picked
          : slotCount <= durations.length
          ? durations[slotCount - 1]
          : null;
      final canSubmit =
          !loading &&
          failure == null &&
          chosen != null &&
          (moving == null
              ? options.any((slot) => slot.start == chosen.start)
              : options.any(chosen.matches));
      final price =
          moving?.price ??
          (field.price == null
              ? null
              : field.price! * (canSubmit ? slotCount : 1));
      final shownPhoto = photo.clamp(
        0,
        field.photos.isEmpty ? 0 : field.photos.length - 1,
      );
      return Scaffold(
        appBar: AppBar(
          title: Text(
            moving == null ? 'Field details' : 'Reschedule reservation',
          ),
          actions: [
            if (moving == null)
              IconButton(
                tooltip: stored ? 'Remove from saved' : 'Save field',
                onPressed: () =>
                    runAction(context, () => repo.toggleFavorite(field.id)),
                icon: Icon(
                  stored ? Icons.favorite : Icons.favorite_border,
                  color: stored ? brandGreen : ink,
                ),
              ),
            const SizedBox(width: 8),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Material(
            color: white,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              price == null ? 'Price pending' : money(price),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              canSubmit
                                  ? '${timeLabel(chosen.start)} - ${timeLabel(chosen.end)}'
                                  : moving == null
                                  ? 'Per slot'
                                  : 'Agreed total',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: busy || price == null
                            ? null
                            : canSubmit
                            ? () => submit(chosen)
                            : () {
                                final target = bookingKey.currentContext;
                                if (target != null) {
                                  Scrollable.ensureVisible(
                                    target,
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeOut,
                                  );
                                }
                              },
                        child: busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                canSubmit
                                    ? (moving == null
                                          ? 'Confirm booking'
                                          : 'Confirm change')
                                    : 'See available times',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: PageBody(
            maxWidth: 820,
            children: [
              if (moving == null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: AspectRatio(
                    aspectRatio: 2,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PageView.builder(
                          controller: gallery,
                          itemCount: field.photos.isEmpty
                              ? 1
                              : field.photos.length,
                          onPageChanged: (value) =>
                              setState(() => photo = value),
                          itemBuilder: (_, index) => VenueImage(
                            photo: field.photos.isEmpty
                                ? null
                                : field.photos[index],
                            sport: field.sport,
                          ),
                        ),
                        if (shownPhoto > 0)
                          Align(
                            alignment: const Alignment(-.92, 0),
                            child: IconButton.filledTonal(
                              tooltip: 'Previous photo',
                              onPressed: () => showPhoto(shownPhoto - 1),
                              icon: const Icon(Icons.chevron_left),
                            ),
                          ),
                        if (shownPhoto + 1 < field.photos.length)
                          Align(
                            alignment: const Alignment(.92, 0),
                            child: IconButton.filledTonal(
                              tooltip: 'Next photo',
                              onPressed: () => showPhoto(shownPhoto + 1),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ),
                        if (field.photos.length > 1)
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Tag(
                              '${shownPhoto + 1} / ${field.photos.length}',
                              color: ink,
                              foreground: white,
                              icon: Icons.collections_outlined,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Tag(field.sport.label, icon: sportIcon(field.sport)),
                  if (field.sport == Sport.football && field.format != null)
                    Tag(field.type, color: surfaceGreen, foreground: ink),
                  if (average != null)
                    Tag(
                      '${average.toStringAsFixed(1)} ($ratingCount)',
                      icon: Icons.star_rounded,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                moving?.fieldName ?? field.name,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(
                moving?.location ?? '${venue.name} · ${venue.location}',
                style: const TextStyle(color: muted),
              ),
              if (moving == null) ...[
                Text(venue.address, style: const TextStyle(color: muted)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => directions(venue),
                    icon: const Icon(Icons.directions_outlined),
                    label: const Text('Get directions'),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Amenities',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                if (venue.amenities.isEmpty)
                  const Text(
                    'No amenities listed.',
                    style: TextStyle(color: muted),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final feature in venue.amenities)
                        Tag(feature, icon: amenityIcon(feature)),
                    ],
                  ),
                if (field.rules.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Field rules',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(field.rules),
                ],
              ] else ...[
                const SizedBox(height: 10),
                Text(
                  'Original time  ${dateLabel(moving.slot.start)}, ${timeLabel(moving.slot.start)}',
                ),
                const Text(
                  'Your agreed price and deposit terms apply to the new slot.',
                  style: TextStyle(color: muted),
                ),
              ],
              const SizedBox(height: 14),
              DepositTerms(
                deposit: deposit,
                deadline: moving?.deadline,
                estimate: moving == null && deposit != null
                    ? repo.now.add(deposit.window)
                    : null,
              ),
              const SizedBox(height: 22),
              KeyedSubtree(
                key: bookingKey,
                child: SectionHeading(
                  'Choose a time',
                  caption: 'Egypt local time',
                  action: IconButton(
                    tooltip: 'Choose another date',
                    onPressed: chooseDate,
                    icon: const Icon(Icons.calendar_today_outlined),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            i == 0 ? 'Today' : dateLabel(cairoDay(today, i)),
                          ),
                          selected: day == cairoDay(today, i),
                          onSelected: (_) => selectDay(cairoDay(today, i)),
                        ),
                      ),
                    if (day.isAfter(cairoDay(today, 6)))
                      ChoiceChip(
                        label: Text(dateLabel(day)),
                        selected: true,
                        onSelected: (_) => chooseDate(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (minute case final filteredMinute?)
                Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    label: Text('Starting at ${clockLabel(filteredMinute)}'),
                    deleteButtonTooltipMessage: 'Show all start times',
                    onDeleted: () => setState(() => minute = null),
                  ),
                ),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: LinearProgressIndicator(
                    semanticsLabel: 'Loading available times',
                  ),
                )
              else if (failure != null)
                EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Could not load available times',
                  body: failure,
                  action: OutlinedButton(
                    onPressed: () => live?.retryAvailability(day),
                    child: const Text('Retry availability'),
                  ),
                )
              else if (options.isEmpty)
                EmptyState(
                  icon: Icons.event_busy_outlined,
                  title: 'No available slots',
                  body: minute != null
                      ? 'Clear the time filter or select another date.'
                      : 'Select another date to check availability.',
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final slot in options)
                      ChoiceChip(
                        label: Text(
                          '${timeLabel(slot.start)} \u2013 ${timeLabel(slot.end)}',
                        ),
                        selected: picked?.matches(slot) ?? false,
                        onSelected: busy
                            ? null
                            : (_) => setState(() {
                                selected = slot;
                                slotCount = 1;
                              }),
                      ),
                  ],
                ),
              if (failure == null && !loading && durations.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: ValueKey((picked?.start, durations.length)),
                  initialValue: slotCount <= durations.length
                      ? slotCount
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Consecutive slots',
                  ),
                  items: [
                    for (var index = 0; index < durations.length; index++)
                      DropdownMenuItem(
                        value: index + 1,
                        child: Text(
                          '${index + 1} ${index == 0 ? 'slot' : 'slots'} - ${durationLabel(durations[index].end.difference(durations[index].start))}',
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) => setState(() => slotCount = value!),
                ),
              ],
              if (canSubmit) ...[
                const SizedBox(height: 12),
                Text(
                  '${dateLabel(chosen.start)} · ${timeLabel(chosen.start)} - ${timeLabel(chosen.end)} Egypt time',
                ),
                Text(
                  'Total duration ${durationLabel(chosen.end.difference(chosen.start))}',
                ),
                if (field.price case final num unit when moving == null)
                  Text(
                    '$slotCount ${slotCount == 1 ? 'slot' : 'slots'} at ${money(unit)} per ${field.schedule?.minutes} min',
                  ),
                if (moving?.unitPrice case final num unit)
                  Text(
                    '${moving!.slotCount} slots originally priced at ${money(unit)} each',
                  ),
                if (price != null) Text('Total ${money(price)}'),
              ],
              if (moving == null && ratings.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionHeading(
                  'Player ratings',
                  caption: '$ratingCount completed-reservation ratings',
                ),
                for (final rating in ratings.where(
                  (rating) => rating.comment.isNotEmpty,
                ))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.star_rounded, color: brandGreen),
                    title: Text('${rating.stars} / 5'),
                    subtitle: Text(rating.comment),
                  ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class BookingConfirmed extends StatelessWidget {
  const BookingConfirmed({
    super.key,
    required this.booking,
    required this.moved,
  });
  final Reservation booking;
  final bool moved;

  @override
  Widget build(BuildContext context) => SubPage(
    title: moved ? 'Reservation updated' : 'Booking confirmed',
    maxWidth: 560,
    children: [
      EmptyState(
        icon: Icons.check_circle_outline,
        title: moved ? 'New time confirmed' : 'You’re booked',
        body:
            '${booking.fieldName}\n${dateLabel(booking.slot.start)} · ${timeLabel(booking.slot.start)} - ${timeLabel(booking.slot.end)} Egypt time · ${durationLabel(booking.duration)}\nReference ${booking.id}',
      ),
      const SizedBox(height: 14),
      DepositTerms(deposit: booking.deposit, deadline: booking.deadline),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Done'),
      ),
    ],
  );
}
