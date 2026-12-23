import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import '../widgets/common.dart';
import '../widgets/field_card.dart';
import 'field_details.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.repo});
  final VertexRepository repo;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final search = TextEditingController();
  final resultsKey = GlobalKey();
  Sport? sport;
  FieldFilter filters = const FieldFilter();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  FieldFilter get current => FieldFilter(
    query: search.text,
    sport: sport,
    governorate: filters.governorate,
    district: filters.district,
    maxPrice: filters.maxPrice,
    date: filters.date,
    minute: filters.minute,
    format: filters.format,
  );

  bool get filtered =>
      filters.governorate.isNotEmpty ||
      filters.district.isNotEmpty ||
      filters.maxPrice != null ||
      filters.date != null ||
      filters.format != null;

  Future<void> filter() async {
    final result = await showModalBottomSheet<FieldFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          _Filters(current: current, today: cairoDay(inCairo(widget.repo.now))),
    );
    if (result != null && mounted) {
      if (widget.repo case final LiveVertexSession session) {
        if (result.date case final day?) session.watchAvailability(day);
      }
      setState(() => filters = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.repo is LiveVertexSession
        ? widget.repo as LiveVertexSession
        : null;
    final catalogueLoading = live?.isLoading(DataFeed.catalogue) ?? false;
    final catalogueError = live?.feedError(DataFeed.catalogue);
    final fields = widget.repo.discover(current);
    final searching = search.text.isNotEmpty || sport != null || filtered;
    return PageBody(
      children: [
        Row(
          children: [
            Icon(Icons.location_on_rounded, size: 18, color: context.vxAccent),
            const SizedBox(width: 5),
            Text(
              'EGYPT',
              style: TextStyle(
                color: context.vxAccent,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.6,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) => ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: constraints.maxWidth >= 700 ? 283 : 235,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const VenueImage(
                    photo: FieldPhoto.asset('assets/venues/district.jpg'),
                    sport: Sport.football,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          deepGreen.withValues(alpha: .96),
                          deepGreen.withValues(alpha: .65),
                          deepGreen.withValues(alpha: .04),
                        ],
                        stops: [0, .47, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 22,
                    right: 22,
                    top: 0,
                    bottom: 0,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'FOOTBALL  /  PADEL',
                            style: TextStyle(
                              color: brandLime,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text.rich(
                            const TextSpan(
                              text: 'Book your\n',
                              children: [
                                TextSpan(
                                  text: 'next game.',
                                  style: TextStyle(color: brandLime),
                                ),
                              ],
                            ),
                            style: Theme.of(context).textTheme.displaySmall!
                                .copyWith(color: white, height: 1.02),
                          ),
                          const SizedBox(height: 13),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: brandLime,
                              foregroundColor: deepGreen,
                            ),
                            onPressed: () {
                              final target = resultsKey.currentContext;
                              if (target != null) {
                                Scrollable.ensureVisible(
                                  target,
                                  duration: const Duration(milliseconds: 320),
                                  curve: Curves.easeOut,
                                );
                              }
                            },
                            label: const Text('Explore fields'),
                            icon: const Icon(Icons.arrow_downward, size: 17),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          key: resultsKey,
          children: [
            Expanded(
              child: TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search fields by name',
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
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Filters',
              style: IconButton.styleFrom(
                minimumSize: const Size(50, 50),
                backgroundColor: filtered
                    ? context.vxSoftGreen
                    : context.vxSurface,
                side: BorderSide(color: context.vxLine),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: filter,
              icon: const Icon(Icons.tune),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          children: [
            ChoiceChip(
              label: const Text('All fields'),
              selected: sport == null,
              onSelected: (_) => setState(() => sport = null),
            ),
            for (final type in Sport.values)
              ChoiceChip(
                avatar: Icon(sportIcon(type), size: 17),
                label: Text(type.label),
                selected: sport == type,
                onSelected: (_) =>
                    setState(() => sport = sport == type ? null : type),
              ),
            if (filtered)
              InputChip(
                label: const Text('Applied filters'),
                onDeleted: () => setState(() => filters = const FieldFilter()),
              ),
          ],
        ),
        const SizedBox(height: 18),
        SectionHeading(
          searching ? 'Matching fields' : 'Find a field',
          caption: catalogueLoading
              ? 'Loading venue listings…'
              : '${fields.length} ${fields.length == 1 ? 'venue listing' : 'venue listings'}',
        ),
        const SizedBox(height: 10),
        if (catalogueLoading && fields.isEmpty)
          const LoadingState(label: 'Loading available fields…')
        else if (catalogueError != null && fields.isEmpty)
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load fields',
            body: catalogueError,
          )
        else if (fields.isEmpty)
          EmptyState(
            icon: Icons.search_off,
            title: 'No fields found',
            body: 'Try another name, location, or time.',
            action: OutlinedButton(
              onPressed: () => setState(() {
                search.clear();
                sport = null;
                filters = const FieldFilter();
              }),
              child: const Text('Clear search and filters'),
            ),
          )
        else
          FieldGrid(
            repo: widget.repo,
            fields: fields,
            initialDate: filters.date,
            initialMinute: filters.minute,
          ),
      ],
    );
  }
}

class FieldGrid extends StatelessWidget {
  const FieldGrid({
    super.key,
    required this.repo,
    required this.fields,
    this.initialDate,
    this.initialMinute,
  });
  final VertexRepository repo;
  final List<SportsField> fields;
  final DateTime? initialDate;
  final int? initialMinute;

  @override
  Widget build(BuildContext context) => GridView.builder(
    padding: EdgeInsets.zero,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: MediaQuery.sizeOf(context).width < 640 ? 600 : 390,
      mainAxisExtent: MediaQuery.textScalerOf(context).scale(14) > 21
          ? 368
          : 312,
      crossAxisSpacing: 14,
      mainAxisSpacing: 14,
    ),
    itemCount: fields.length,
    itemBuilder: (context, index) {
      final f = fields[index];
      return FieldCard(
        repo: repo,
        field: f,
        onOpen: () => openPage<void>(
          context,
          FieldDetails(
            repo: repo,
            fieldId: f.id,
            initialDate: initialDate,
            initialMinute: initialMinute,
          ),
        ),
      );
    },
  );
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({
    super.key,
    required this.repo,
    required this.discover,
  });
  final VertexRepository repo;
  final VoidCallback discover;

  @override
  Widget build(BuildContext context) {
    final live = repo is LiveVertexSession ? repo as LiveVertexSession : null;
    final loading =
        (live?.isLoading(DataFeed.favorites) ?? false) ||
        (live?.isLoading(DataFeed.catalogue) ?? false);
    final error =
        live?.feedError(DataFeed.favorites) ??
        live?.feedError(DataFeed.catalogue);
    final saved = repo.favorites;
    return PageBody(
      children: [
        const SectionHeading(
          'Saved fields',
          caption: 'Keep your favorite places to play in one spot.',
        ),
        const SizedBox(height: 16),
        if (loading && saved.isEmpty)
          const LoadingState(label: 'Loading saved fields…')
        else if (error != null && saved.isEmpty)
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load saved fields',
            body: error,
          )
        else if (saved.isEmpty)
          EmptyState(
            icon: Icons.favorite_border,
            title: 'No saved fields yet',
            body: 'Tap the heart on a field to save it.',
            action: FilledButton(
              onPressed: discover,
              child: const Text('Browse fields'),
            ),
          )
        else
          FieldGrid(repo: repo, fields: saved),
      ],
    );
  }
}

class _Filters extends StatefulWidget {
  const _Filters({required this.current, required this.today});
  final FieldFilter current;
  final DateTime today;

  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  final form = GlobalKey<FormState>();
  late final governorate = TextEditingController(
    text: widget.current.governorate,
  );
  late final district = TextEditingController(text: widget.current.district);
  late final price = TextEditingController(
    text: widget.current.maxPrice?.toString(),
  );
  late DateTime? day = widget.current.date;
  late int? minute = widget.current.minute;
  late int? format = widget.current.format;

  @override
  void dispose() {
    governorate.dispose();
    district.dispose();
    price.dispose();
    super.dispose();
  }

  Future<void> chooseDate() async {
    final today = widget.today;
    final selected = await showDatePicker(
      context: context,
      initialDate: day != null && !day!.isBefore(today) ? day! : today,
      firstDate: today,
      lastDate: lastCalendarDate,
    );
    if (selected != null && mounted) setState(() => day = cairoDay(selected));
  }

  Future<void> chooseTime() async {
    final current = minute ?? 1080;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (selected != null && mounted) {
      setState(() => minute = selected.hour * 60 + selected.minute);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Form(
        key: form,
        child: PageBody(
          maxWidth: 540,
          children: [
            const SectionHeading('Filter fields'),
            const SizedBox(height: 12),
            TextFormField(
              controller: governorate,
              decoration: const InputDecoration(labelText: 'Governorate'),
            ),
            const SizedBox(height: 9),
            TextFormField(
              controller: district,
              decoration: const InputDecoration(labelText: 'District'),
            ),
            const SizedBox(height: 9),
            TextFormField(
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Maximum price (EGP)',
              ),
              validator: (value) =>
                  value!.trim().isEmpty || parseEgp(value) != null
                  ? null
                  : 'Enter a valid price',
            ),
            const SizedBox(height: 9),
            DropdownButtonFormField<int>(
              initialValue: format ?? 0,
              decoration: const InputDecoration(labelText: 'Football format'),
              items: [
                const DropdownMenuItem(value: 0, child: Text('Any format')),
                for (final size in [5, 7, 11])
                  DropdownMenuItem(value: size, child: Text('$size-a-side')),
              ],
              onChanged: (value) =>
                  setState(() => format = value == 0 ? null : value),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: chooseDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 17),
                  label: Text(day == null ? 'Pick date' : dateLabel(day!)),
                ),
                OutlinedButton.icon(
                  onPressed: day == null ? null : chooseTime,
                  icon: const Icon(Icons.schedule, size: 17),
                  label: Text(
                    minute == null ? 'Pick time' : clockLabel(minute!),
                  ),
                ),
                if (day != null)
                  TextButton(
                    onPressed: () => setState(() {
                      day = null;
                      minute = null;
                    }),
                    child: const Text('Clear date and time'),
                  ),
                if (minute != null)
                  TextButton(
                    onPressed: () => setState(() => minute = null),
                    child: const Text('Clear time'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                Navigator.pop(
                  context,
                  FieldFilter(
                    governorate: governorate.text.trim(),
                    district: district.text.trim(),
                    maxPrice: parseEgp(price.text),
                    date: day,
                    minute: minute,
                    format: format,
                  ),
                );
              },
              child: const Text('Apply filters'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, const FieldFilter()),
              child: const Text('Reset filters'),
            ),
          ],
        ),
      ),
    ),
  );
}
