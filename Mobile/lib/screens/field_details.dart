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
  List<Slot> selectedSlots = [];
  Slot? movingSelection;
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
      selectedSlots = [];
      movingSelection = null;
    });
  }

  bool _isStillValid(List<Slot> current, List<Slot> available) {
    if (current.isEmpty) return false;
    for (var i = 0; i < current.length; i++) {
      final slot = current[i];
      if (!available.any(slot.matches)) return false;
      if (i > 0 && !current[i - 1].end.isAtSameMomentAs(slot.start)) {
        return false;
      }
    }
    return true;
  }

  void _toggleSlot(Slot tapped, List<Slot> available) {
    if (busy) return;
    final active = _isStillValid(selectedSlots, available)
        ? List<Slot>.of(selectedSlots)
        : <Slot>[];

    if (active.isEmpty) {
      setState(() => selectedSlots = [tapped]);
      return;
    }

    final existingIndex = active.indexWhere(tapped.matches);
    if (existingIndex != -1) {
      if (active.length == 1) {
        setState(() => selectedSlots = []);
      } else if (existingIndex == 0) {
        setState(() => selectedSlots = active.sublist(1));
      } else if (existingIndex == active.length - 1) {
        setState(() => selectedSlots = active.sublist(0, active.length - 1));
      } else {
        message(
          context,
          'Deselect from the start or end of your range to keep slots consecutive.',
        );
      }
      return;
    }

    // Extending immediately before the first or after the last slot.
    if (tapped.end.isAtSameMomentAs(active.first.start)) {
      setState(() => selectedSlots = [tapped, ...active]);
      return;
    }
    if (tapped.start.isAtSameMomentAs(active.last.end)) {
      setState(() => selectedSlots = [...active, tapped]);
      return;
    }

    // Tapping a slot further away: fill the range only if every intervening
    // slot is available and strictly consecutive (no gaps or booked slots).
    final start = tapped.start.isBefore(active.first.start)
        ? tapped.start
        : active.first.start;
    final end = tapped.end.isAfter(active.last.end)
        ? tapped.end
        : active.last.end;
    final bridge = consecutiveIntervals(
      available.where((slot) => !slot.start.isBefore(start)),
      start,
    ).where((interval) => interval.end.isAtSameMomentAs(end)).firstOrNull;
    if (bridge != null) {
      final expanded = available
          .where((slot) => !slot.start.isBefore(start) && !slot.end.isAfter(end))
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      if (_isStillValid(expanded, available)) {
        setState(() => selectedSlots = expanded);
        return;
      }
    }

    message(
      context,
      'Select consecutive available time slots. Clear your selection to pick a different time.',
    );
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
        setState(() {
          selectedSlots = [];
          movingSelection = null;
        });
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

      final activeRange = moving == null && _isStillValid(selectedSlots, options)
          ? selectedSlots
          : const <Slot>[];
      final chosen = moving != null
          ? (movingSelection != null && options.any(movingSelection!.matches)
                ? movingSelection
                : null)
          : (activeRange.isEmpty
                ? null
                : Slot(activeRange.first.start, activeRange.last.end));
      final slotCount = moving != null
          ? moving.slotCount
          : (activeRange.isEmpty ? 1 : activeRange.length);
      final canSubmit = !loading && failure == null && chosen != null;
      final price =
          moving?.price ??
          (field.price == null
              ? null
              : field.price! * (canSubmit ? slotCount : 1));
      final shownPhoto = photo.clamp(
        0,
        field.photos.isEmpty ? 0 : field.photos.length - 1,
      );
      final textTheme = Theme.of(context).textTheme;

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
                  color: stored ? context.vxAccent : context.vxInk,
                ),
              ),
            const SizedBox(width: 8),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: context.vxSurface,
            border: Border(top: BorderSide(color: context.vxLine)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: context.isDark ? 0.30 : 0.08,
                ),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                price == null ? 'Price pending' : money(price),
                                style: textTheme.titleLarge!.copyWith(
                                  color: context.vxHeading,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Text(
                              canSubmit
                                  ? '${durationLabel(chosen.end.difference(chosen.start))} · ${timeLabel(chosen.start)} – ${timeLabel(chosen.end)}'
                                  : moving == null
                                  ? (field.schedule == null
                                        ? 'Per slot'
                                        : 'Per ${field.schedule!.minutes} min slot')
                                  : 'Agreed total',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.vxMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: FilledButton(
                          onPressed: busy || price == null
                              ? null
                              : canSubmit
                              ? () => submit(chosen)
                              : () {
                                  final target = bookingKey.currentContext;
                                  if (target != null) {
                                    Scrollable.ensureVisible(
                                      target,
                                      duration: const Duration(
                                        milliseconds: 300,
                                      ),
                                      curve: Curves.easeOut,
                                    );
                                  }
                                },
                          child: busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: white,
                                  ),
                                )
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    canSubmit
                                        ? (moving == null
                                              ? 'Confirm booking'
                                              : 'Confirm change')
                                        : 'See available times',
                                    maxLines: 1,
                                  ),
                                ),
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            children: [
              if (moving == null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: AspectRatio(
                    aspectRatio: 16 / 10,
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
                            fit: BoxFit.contain,
                            backgroundColor: deepGreen,
                          ),
                        ),
                        if (shownPhoto > 0)
                          Align(
                            alignment: const Alignment(-.94, 0),
                            child: IconButton.filledTonal(
                              style: IconButton.styleFrom(
                                backgroundColor: white.withValues(alpha: 0.92),
                                foregroundColor: deepGreen,
                              ),
                              tooltip: 'Previous photo',
                              onPressed: () => showPhoto(shownPhoto - 1),
                              icon: const Icon(Icons.chevron_left),
                            ),
                          ),
                        if (shownPhoto + 1 < field.photos.length)
                          Align(
                            alignment: const Alignment(.94, 0),
                            child: IconButton.filledTonal(
                              style: IconButton.styleFrom(
                                backgroundColor: white.withValues(alpha: 0.92),
                                foregroundColor: deepGreen,
                              ),
                              tooltip: 'Next photo',
                              onPressed: () => showPhoto(shownPhoto + 1),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ),
                        if (field.photos.length > 1)
                          Positioned(
                            right: 12,
                            bottom: 12,
                            child: Tag(
                              '${shownPhoto + 1} / ${field.photos.length}',
                              color: deepGreen.withValues(alpha: 0.85),
                              foreground: white,
                              icon: Icons.collections_outlined,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Tag(field.sport.label, icon: sportIcon(field.sport)),
                  if (field.sport == Sport.football && field.format != null)
                    Tag(
                      field.type,
                      color: context.vxSurfaceGreen,
                      foreground: context.vxHeading,
                      icon: Icons.groups_outlined,
                    ),
                  if (average != null)
                    Tag(
                      '${average.toStringAsFixed(1)} ($ratingCount)',
                      color: context.vxSoftGreen,
                      foreground: context.vxAccent,
                      icon: Icons.star_rounded,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                moving?.fieldName ?? field.name,
                style: textTheme.headlineMedium!.copyWith(
                  color: context.vxHeading,
                ),
              ),
              const SizedBox(height: 12),
              if (moving == null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: context.vxSoftGreen,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.location_on_outlined,
                                color: context.vxAccent,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${venue.name} · ${venue.location}',
                                    style: textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    venue.address,
                                    style: TextStyle(
                                      color: context.vxMuted,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: () => directions(venue),
                            icon: const Icon(
                              Icons.directions_outlined,
                              size: 18,
                            ),
                            label: const Text('Get directions'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: context.vxSoftGreen,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.sell_outlined,
                            color: context.vxAccent,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Slot pricing',
                                style: TextStyle(
                                  color: context.vxMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                field.price == null
                                    ? 'Price pending'
                                    : '${money(field.price!)} per ${field.schedule?.minutes ?? 60}-minute slot',
                                style: textTheme.titleMedium!.copyWith(
                                  color: context.vxHeading,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Amenities',
                  style: textTheme.titleLarge!.copyWith(
                    color: context.vxHeading,
                  ),
                ),
                const SizedBox(height: 10),
                if (venue.amenities.isEmpty)
                  Text(
                    'No amenities listed.',
                    style: TextStyle(color: context.vxMuted),
                  )
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final feature in venue.amenities)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: context.vxSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: context.vxLine),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: context.vxSoftGreen,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  amenityIcon(feature),
                                  size: 16,
                                  color: context.vxAccent,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                feature,
                                style: TextStyle(
                                  color: context.vxInk,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                if (field.rules.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: context.vxSurfaceGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.info_outline,
                              color: context.vxHeading,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Field rules',
                                  style: textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  field.rules,
                                  style: TextStyle(
                                    color: context.vxMuted,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ] else ...[
                Text(moving.location, style: TextStyle(color: context.vxMuted)),
                const SizedBox(height: 8),
                Text(
                  'Original time  ${dateLabel(moving.slot.start)}, ${timeLabel(moving.slot.start)}',
                ),
                Text(
                  'Your agreed price and deposit terms apply to the new slot.',
                  style: TextStyle(color: context.vxMuted),
                ),
              ],
              const SizedBox(height: 16),
              DepositTerms(
                deposit: deposit,
                deadline: moving?.deadline,
                estimate: moving == null && deposit != null
                    ? repo.now.add(deposit.window)
                    : null,
                showExternalPaymentNote: false,
              ),
              const SizedBox(height: 24),
              KeyedSubtree(
                key: bookingKey,
                child: SectionHeading(
                  'Choose a time',
                  caption: moving == null
                      ? 'Egypt local time · Tap consecutive slots to extend your booking.'
                      : 'Egypt local time',
                  action: IconButton(
                    tooltip: 'Choose another date',
                    onPressed: chooseDate,
                    icon: const Icon(Icons.calendar_today_outlined),
                  ),
                ),
              ),
              const SizedBox(height: 10),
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
              const SizedBox(height: 10),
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
                  runSpacing: 8,
                  children: [
                    for (final slot in options)
                      Builder(
                        builder: (context) {
                          final isSelected = moving == null
                              ? activeRange.any(slot.matches)
                              : (movingSelection?.matches(slot) ?? false);
                          return ChoiceChip(
                            showCheckmark: true,
                            selectedColor: brandGreen,
                            checkmarkColor: white,
                            side: BorderSide(
                              color: isSelected
                                  ? (context.isDark ? brandLime : brandGreen)
                                  : context.vxLine,
                              width: isSelected ? 1.4 : 1.0,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            label: Text(
                              '${timeLabel(slot.start)} \u2013 ${timeLabel(slot.end)}',
                              style: TextStyle(
                                color: isSelected ? white : context.vxInk,
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                            selected: isSelected,
                            onSelected: busy
                                ? null
                                : (_) {
                                    if (moving != null) {
                                      setState(
                                        () => movingSelection = isSelected
                                            ? null
                                            : slot,
                                      );
                                    } else {
                                      _toggleSlot(slot, options);
                                    }
                                  },
                          );
                        },
                      ),
                  ],
                ),
              if (canSubmit) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.vxSoftGreen,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.vxAccentBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.event_available_rounded,
                            color: context.vxAccent,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Booking summary',
                              style: textTheme.titleMedium!.copyWith(
                                color: context.vxHeading,
                              ),
                            ),
                          ),
                          if (moving == null)
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => setState(() => selectedSlots = []),
                              child: const Text('Clear'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${dateLabel(chosen.start)} · ${timeLabel(chosen.start)} – ${timeLabel(chosen.end)} Egypt time',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: context.vxHeading,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Total duration ${durationLabel(chosen.end.difference(chosen.start))}',
                        style: TextStyle(color: context.vxInk),
                      ),
                      if (field.price case final num unit when moving == null)
                        Text(
                          '$slotCount ${slotCount == 1 ? 'slot' : 'slots'} at ${money(unit)} per ${field.schedule?.minutes} min',
                          style: TextStyle(color: context.vxMuted),
                        ),
                      if (moving?.unitPrice case final num unit)
                        Text(
                          '${moving!.slotCount} slots originally priced at ${money(unit)} each',
                          style: TextStyle(color: context.vxMuted),
                        ),
                      if (price != null) ...[
                        const Divider(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Total price',
                                style: TextStyle(
                                  color: context.vxHeading,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  money(price),
                                  style: textTheme.titleLarge!.copyWith(
                                    color: context.vxAccent,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (deposit != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Applicable deposit · ${money(deposit.amount)}',
                          style: TextStyle(
                            color: context.vxMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (moving == null && ratings.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeading(
                  'Player ratings',
                  caption: '$ratingCount completed-reservation ratings',
                ),
                const SizedBox(height: 6),
                for (final rating in ratings.where(
                  (rating) => rating.comment.isNotEmpty,
                ))
                  Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.star_rounded,
                        color: context.vxAccent,
                      ),
                      title: Text(
                        '${rating.stars} / 5',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(rating.comment),
                    ),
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
