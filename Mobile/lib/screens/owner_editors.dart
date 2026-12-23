import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../models/vertex_models.dart';
import '../services/field_photo.dart';
import '../services/photo_picker.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import '../widgets/common.dart';
import 'location_picker.dart';

class FacilityEditor extends StatefulWidget {
  const FacilityEditor({
    super.key,
    required this.repo,
    this.facility,
    this.locationPickerBuilder,
  });
  final VertexRepository repo;
  final Facility? facility;
  @visibleForTesting
  final Widget Function(LatLng? initial)? locationPickerBuilder;

  @override
  State<FacilityEditor> createState() => _FacilityEditorState();
}

class _FacilityEditorState extends State<FacilityEditor> {
  final form = GlobalKey<FormState>();
  final locationFieldKey = GlobalKey<FormFieldState<LatLng>>();
  late final name = TextEditingController(text: widget.facility?.name);
  late final governorate = TextEditingController(
    text: widget.facility?.governorate,
  );
  late final district = TextEditingController(text: widget.facility?.district);
  late final address = TextEditingController(text: widget.facility?.address);
  late LatLng? location = switch (widget.facility) {
    final facility? when facility.hasLocation => LatLng(
      facility.latitude,
      facility.longitude,
    ),
    _ => null,
  };
  late final amenities = <String>{...?widget.facility?.amenities};
  late final amenityChoices = {...amenityIcons.keys, ...amenities};
  late final sports = <Sport>{...?widget.facility?.sports};
  bool saving = false;

  @override
  void dispose() {
    for (final controller in [name, governorate, district, address]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> chooseLocation() async {
    final picker =
        widget.locationPickerBuilder?.call(location) ??
        LocationPicker(initial: location);
    final selected = await openPage<LatLng>(context, picker);
    if (selected != null &&
        validCoordinates(selected.latitude, selected.longitude) &&
        mounted) {
      setState(() => location = selected);
      locationFieldKey.currentState?.didChange(selected);
      locationFieldKey.currentState?.validate();
    }
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    final pin = location;
    if (pin == null || !validCoordinates(pin.latitude, pin.longitude)) {
      message(context, 'Select the facility location on the map.');
      return;
    }
    final repo = widget.repo;
    setState(() => saving = true);
    try {
      await runAction(context, () async {
        await repo.saveFacility(
          Facility(
            id: widget.facility?.id ?? '',
            ownerId: repo.account!.id,
            name: name.text.trim(),
            governorate: governorate.text.trim(),
            district: district.text.trim(),
            address: address.text.trim(),
            latitude: pin.latitude,
            longitude: pin.longitude,
            sports: sports,
            amenities: amenities.toList(),
          ),
        );
        if (mounted) {
          message(context, 'Facility saved.');
          Navigator.pop(context);
        }
      });
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: widget.facility == null ? 'Add facility' : 'Edit facility',
    children: [
      Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _input(name, 'Facility name', validator: requiredText),
            _input(governorate, 'Governorate', validator: requiredText),
            _input(district, 'District', validator: requiredText),
            _input(
              address,
              'Full Address',
              validator: requiredText,
              hint: 'Building 12, Street 9, near the metro entrance',
            ),
            FormField<LatLng>(
              key: locationFieldKey,
              initialValue: location,
              validator: (value) {
                final pin = location ?? value;
                if (pin == null ||
                    !validCoordinates(pin.latitude, pin.longitude)) {
                  return 'Select the facility location on the map.';
                }
                return null;
              },
              builder: (field) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: saving ? null : chooseLocation,
                    icon: const Icon(Icons.place_outlined),
                    label: Text(
                      location == null
                          ? 'Select Location on Map'
                          : 'Change Location on Map',
                    ),
                  ),
                  if (location case final pin?) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: context.vxSoftGreen,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: context.vxAccentBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: context.vxAccent,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Location selected',
                                  style: TextStyle(
                                    color: context.vxHeading,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${pin.latitude.toStringAsFixed(6)}, ${pin.longitude.toStringAsFixed(6)}',
                                  style: TextStyle(
                                    color: context.vxMuted,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (field.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(
                        field.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'Amenities',
                    style: Theme.of(context).textTheme.headlineSmall!.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: amenities.isEmpty
                        ? context.vxSurfaceGreen
                        : context.vxSoftGreen,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: amenities.isEmpty
                          ? context.vxLine
                          : context.vxAccentBorder,
                    ),
                  ),
                  child: Text(
                    '${amenities.length} / 16 selected',
                    style: TextStyle(
                      color: amenities.isEmpty
                          ? context.vxMuted
                          : context.vxAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final choice in amenityChoices)
                  _AmenityOption(
                    label: choice,
                    icon: amenityIcon(choice),
                    selected: amenities.contains(choice),
                    enabled:
                        !saving &&
                        (amenities.contains(choice) || amenities.length < 16),
                    onTap: () => setState(() {
                      if (amenities.contains(choice)) {
                        amenities.remove(choice);
                      } else {
                        amenities.add(choice);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Supported sports',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final sport in Sport.values)
                  FilterChip(
                    label: Text(sport.label),
                    avatar: Icon(sportIcon(sport), size: 16),
                    selected: sports.contains(sport),
                    onSelected: (on) => setState(() {
                      if (on) {
                        sports.add(sport);
                      } else {
                        sports.remove(sport);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: saving ? null : save,
              child: Text(saving ? 'Saving…' : 'Save facility'),
            ),
          ],
        ),
      ),
    ],
  );
}

class _AmenityOption extends StatelessWidget {
  const _AmenityOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Opacity(
      opacity: enabled ? 1.0 : 0.5,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: enabled ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? context.vxSoftGreen : context.vxSurface,
              borderRadius: radius,
              border: Border.all(
                color: selected
                    ? (context.isDark ? brandLime : brandGreen)
                    : context.vxLine,
                width: selected ? 1.6 : 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: selected
                        ? (context.isDark ? brandLime : brandGreen)
                        : context.vxSurfaceGreen,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 16,
                    color: selected
                        ? (context.isDark ? deepGreen : white)
                        : context.vxMuted,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? context.vxChipSelectedText
                        : context.vxInk,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Icon(
                    Icons.check_circle_rounded,
                    size: 17,
                    color: context.vxAccent,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FieldEditor extends StatefulWidget {
  const FieldEditor({
    super.key,
    required this.repo,
    required this.facility,
    this.field,
  });
  final VertexRepository repo;
  final Facility facility;
  final SportsField? field;

  @override
  State<FieldEditor> createState() => _FieldEditorState();
}

class _FieldEditorState extends State<FieldEditor> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.field?.name);
  late final price = TextEditingController(
    text: widget.field?.price?.toString(),
  );
  late final rules = TextEditingController(text: widget.field?.rules);
  late final duration = TextEditingController(
    text: (widget.field?.schedule?.minutes ?? 60).toString(),
  );
  late final depositAmount = TextEditingController(
    text: widget.field?.deposit?.amount.toString(),
  );
  late final depositContact = TextEditingController(
    text: widget.field?.deposit?.contact,
  );
  late final depositInstructions = TextEditingController(
    text: widget.field?.deposit?.instructions,
  );
  late final depositWindow = TextEditingController(
    text: widget.field?.deposit?.window.inMinutes.toString(),
  );
  late final photos = <FieldPhoto>[...?widget.field?.photos];
  late final hours = <int, DailyHours>{...?widget.field?.schedule?.hours};
  late Sport sport = widget.field?.sport ?? widget.facility.sports.first;
  late int format = widget.field?.format ?? 5;
  late bool depositOn = widget.field?.deposit != null;
  bool picking = false;

  @override
  void dispose() {
    for (final controller in [
      name,
      price,
      rules,
      duration,
      depositAmount,
      depositContact,
      depositInstructions,
      depositWindow,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> editHours(int weekday) async {
    final current = hours[weekday];
    final result = await showDialog<DailyHours>(
      context: context,
      builder: (_) =>
          _HoursDialog(label: weekdays[weekday - 1], hours: current),
    );
    if (result != null && mounted) {
      setState(() {
        if (result.close == 0) {
          hours.remove(weekday);
        } else {
          hours[weekday] = result;
        }
      });
    }
  }

  Future<void> photo([int? index]) async {
    if (picking ||
        saving ||
        (index == null && photos.length >= maxFieldPhotos)) {
      return;
    }
    setState(() => picking = true);
    try {
      final bytes = await pickVenuePhoto();
      if (bytes != null && mounted) {
        final prepared = await prepareFieldPhoto(bytes);
        if (!mounted) return;
        setState(() {
          final image = FieldPhoto.upload(prepared);
          if (index == null) {
            photos.add(image);
          } else {
            photos[index] = image;
          }
        });
      }
    } on FormatException catch (e) {
      if (mounted) message(context, e.message);
    } on PlatformException catch (e) {
      if (mounted) message(context, e.message ?? 'Could not open photos.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  bool saving = false;

  Future<void> save() async {
    if (picking || saving || !form.currentState!.validate()) return;
    final activeDeposit = depositOn
        ? Deposit(
            parseEgp(depositAmount.text)!,
            depositContact.text.trim(),
            depositInstructions.text.trim(),
            Duration(minutes: int.parse(depositWindow.text.trim())),
          )
        : null;
    setState(() => saving = true);
    try {
      await runAction(context, () async {
        await widget.repo.saveField(
          SportsField(
            id: widget.field?.id ?? '',
            facilityId: widget.facility.id,
            name: name.text.trim(),
            sport: sport,
            format: sport == Sport.football ? format : null,
            price: parseEgp(price.text),
            schedule: hours.isEmpty
                ? null
                : Schedule(hours, int.parse(duration.text.trim())),
            deposit: activeDeposit,
            photos: List.of(photos),
            rules: rules.text.trim(),
          ),
        );
        if (mounted) {
          message(context, 'Field saved.');
          Navigator.pop(context);
        }
      });
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: widget.field == null ? 'Add field' : 'Edit field',
    children: [
      Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _input(name, 'Field name', validator: requiredText),
            DropdownButtonFormField<Sport>(
              initialValue: sport,
              decoration: const InputDecoration(labelText: 'Sport'),
              items: [
                for (final type in widget.facility.sports)
                  DropdownMenuItem(value: type, child: Text(type.label)),
              ],
              onChanged: (value) => setState(() => sport = value!),
            ),
            if (sport == Sport.football) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: format,
                decoration: const InputDecoration(labelText: 'Football format'),
                items: [
                  for (final size in [5, 7, 11])
                    DropdownMenuItem(value: size, child: Text('$size-a-side')),
                ],
                onChanged: (value) => setState(() => format = value!),
              ),
            ],
            const SizedBox(height: 10),
            _input(
              price,
              'Price per slot (EGP)',
              validator: (value) => value == null || value.trim().isEmpty
                  ? null
                  : _positiveEgp(value),
              keyboard: const TextInputType.numberWithOptions(decimal: true),
            ),
            _input(rules, 'Field rules', lines: 3),
            const SectionHeading('Photos'),
            if (widget.repo is LiveVertexSession)
              Text(
                'Up to three JPEG, PNG, or WebP photos. Images are resized automatically.',
                style: TextStyle(color: context.vxMuted),
              ),
            const SizedBox(height: 8),
            if (photos.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < photos.length; i++)
                    SizedBox(
                      width: 209,
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            SizedBox(
                              height: 90,
                              child: VenueImage(photo: photos[i], sport: sport),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                TextButton(
                                  onPressed: picking || saving
                                      ? null
                                      : () => photo(i),
                                  child: const Text('Replace'),
                                ),
                                IconButton(
                                  tooltip: 'Remove photo ${i + 1}',
                                  onPressed: picking || saving
                                      ? null
                                      : () =>
                                            setState(() => photos.removeAt(i)),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.add_photo_alternate_outlined),
                onPressed: picking || saving || photos.length >= maxFieldPhotos
                    ? null
                    : () => photo(),
                label: const Text('Add photo'),
              ),
            ),
            const SizedBox(height: 12),
            const SectionHeading(
              'Weekly availability',
              caption: 'Egypt local time. A price and weekly schedule are required to accept bookings.',
            ),
            const SizedBox(height: 10),
            _input(
              duration,
              'Slot duration (minutes)',
              validator: (value) {
                if (hours.isEmpty) return null;
                final invalid = _positive(value);
                if (invalid != null) return invalid;
                final minutes = int.parse(value!.trim());
                if (hours.values.any((day) => day.close - day.open < minutes)) {
                  return 'A slot must fit within the hours on every open day';
                }
                return null;
              },
              keyboard: TextInputType.number,
            ),
            Card(
              child: Column(
                children: [
                  for (var i = 1; i <= 7; i++)
                    ListTile(
                      title: Text(weekdays[i - 1]),
                      subtitle: Text(
                        hours[i] == null
                            ? 'Closed'
                            : '${clockLabel(hours[i]!.open)} – ${hours[i]!.close == 1440 ? 'Midnight' : clockLabel(hours[i]!.close)}',
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => editHours(i),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const SectionHeading('Deposit terms'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: depositOn,
              title: const Text('Require an external deposit'),
              onChanged: (value) => setState(() => depositOn = value),
            ),
            if (depositOn) ...[
              _input(
                depositAmount,
                'Deposit amount (EGP)',
                validator: _positiveEgp,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
              ),
              _input(
                depositContact,
                'Payment number or contact',
                validator: requiredText,
                keyboard: TextInputType.phone,
              ),
              _input(
                depositInstructions,
                'Payment instructions',
                validator: requiredText,
                lines: 2,
              ),
              _input(
                depositWindow,
                'Minutes after confirmation',
                validator: _positive,
                keyboard: TextInputType.number,
              ),
            ],
            const SizedBox(height: 10),
            FilledButton(
              onPressed: picking || saving ? null : save,
              child: Text(saving ? 'Saving…' : 'Save field'),
            ),
          ],
        ),
      ),
    ],
  );
}

class _HoursDialog extends StatefulWidget {
  const _HoursDialog({required this.label, this.hours});
  final String label;
  final DailyHours? hours;

  @override
  State<_HoursDialog> createState() => _HoursDialogState();
}

class _HoursDialogState extends State<_HoursDialog> {
  late int start = widget.hours?.open ?? 540;
  late int end = widget.hours?.close ?? 1380;

  Future<void> choose(bool opening) async {
    final value = (opening ? start : end) % 1440;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
    );
    if (selected != null && mounted) {
      setState(() {
        final minute = selected.hour * 60 + selected.minute;
        if (opening) {
          start = minute;
        } else {
          end = minute == 0 ? 1440 : minute;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${widget.label} hours'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: const Text('Opening time'),
          subtitle: Text(clockLabel(start)),
          onTap: () => choose(true),
        ),
        ListTile(
          title: const Text('Closing time'),
          subtitle: Text(end == 1440 ? 'Midnight' : clockLabel(end)),
          onTap: () => choose(false),
        ),
        if (end <= start)
          Text(
            'Closing time must be after opening.',
            style: TextStyle(color: context.vxError),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, const DailyHours(0, 0)),
        child: const Text('Set closed'),
      ),
      FilledButton(
        onPressed: end <= start
            ? null
            : () => Navigator.pop(context, DailyHours(start, end)),
        child: const Text('Save hours'),
      ),
    ],
  );
}

Widget _input(
  TextEditingController controller,
  String label, {
  String? Function(String?)? validator,
  TextInputType? keyboard,
  int lines = 1,
  String? hint,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: TextFormField(
    controller: controller,
    validator: validator,
    keyboardType: keyboard,
    maxLines: lines,
    decoration: InputDecoration(labelText: label, hintText: hint),
  ),
);

String? _positive(String? value) => (int.tryParse(value?.trim() ?? '') ?? 0) > 0
    ? null
    : 'Enter a positive whole number';
String? _positiveEgp(String? value) => (parseEgp(value) ?? 0) > 0
    ? null
    : 'Enter a positive amount with up to two decimals';
