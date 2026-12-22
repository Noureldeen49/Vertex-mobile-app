DateTime _lastFriday(int year, int month) {
  final end = DateTime.utc(year, month + 1, 0);
  return end.subtract(Duration(days: (end.weekday - DateTime.friday) % 7));
}

// Egypt's current civil-time rules, applied to the app's booking horizon.
DateTime inCairo(DateTime instant) {
  final utc = instant.toUtc();
  final start = _lastFriday(utc.year, 4).subtract(const Duration(hours: 2));
  final end = _lastFriday(utc.year, 10).subtract(const Duration(hours: 3));
  final summer = utc.year >= 2023 && !utc.isBefore(start) && utc.isBefore(end);
  return utc.add(Duration(hours: summer ? 3 : 2));
}

DateTime cairoDay(DateTime day, [int offset = 0]) =>
    DateTime.utc(day.year, day.month, day.day + offset);

// Material's editable date field uses a four-digit calendar year.
final lastCalendarDate = DateTime.utc(9999, 12, 31);

DateTime? atMinute(DateTime day, int minute) {
  final wall = DateTime.utc(day.year, day.month, day.day, 0, minute);
  for (final offset in [3, 2]) {
    final utc = wall.subtract(Duration(hours: offset));
    if (inCairo(utc) == wall) return utc;
  }
  return null;
}

String clockLabel(int minute) {
  final hour = minute ~/ 60 % 24;
  final display = hour % 12 == 0 ? 12 : hour % 12;
  return '$display:${(minute % 60).toString().padLeft(2, '0')} ${hour >= 12 ? 'PM' : 'AM'}';
}

String timeLabel(DateTime instant) {
  final time = inCairo(instant);
  return clockLabel(time.hour * 60 + time.minute);
}

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String dateLabel(DateTime date) {
  final local = inCairo(date);
  return '${weekdays[local.weekday - 1]}, ${local.day} ${months[local.month - 1]}';
}

String money(num amount) =>
    'EGP ${amount.toStringAsFixed(amount % 1 == 0 ? 0 : 2)}';

num? parseEgp(String? input) {
  final value = input?.trim() ?? '';
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value)) return null;
  final amount = num.tryParse(value);
  return amount != null && amount.isFinite ? amount : null;
}

String normalizeEmail(String email) => email.trim().toLowerCase();
String? requiredText(String? value) =>
    value == null || value.trim().isEmpty ? 'Required' : null;
String? accountNameError(String? value) =>
    requiredText(value) ??
    ((value?.trim().runes.length ?? 0) > 100
        ? 'Use at most 100 characters'
        : null);
String? emailError(String? value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
    ? null
    : 'Enter a valid email address';
String? passwordError(String? value) =>
    (value?.length ?? 0) >= 8 ? null : 'Use at least 8 characters';

String? normalizedPhone(String? value) {
  final input = (value ?? '').trim().replaceAllMapped(
    RegExp('[\u0660-\u0669\u06F0-\u06F9]'),
    (match) => (match[0]!.codeUnitAt(0) % 16).toString(),
  );
  var number = input.replaceAll(RegExp(r'[ ()-]'), '');
  if (RegExp(r'^0(?:1[0125][0-9]{8}|2[0-9]{8}|[3-9][0-9]{7,8})$')
      .hasMatch(number)) {
    number = '+20${number.substring(1)}';
  } else if (number.startsWith('00')) {
    number = '+${number.substring(2)}';
  }
  if (number.startsWith('+20')) {
    return RegExp(r'^\+20(?:1[0125][0-9]{8}|2[0-9]{8}|[3-9][0-9]{7,8})$')
            .hasMatch(number)
        ? number
        : null;
  }
  return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(number) ? number : null;
}

String? phoneError(String? value) =>
    requiredText(value) ??
    (normalizedPhone(value) == null
        ? 'Enter a valid Egyptian number or include the country code'
        : null);

String durationLabel(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  return [
    if (hours > 0) '$hours h',
    if (minutes > 0 || hours == 0) '$minutes min',
  ].join(' ');
}
