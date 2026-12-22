import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';

Future<T?> openPage<T>(BuildContext context, Widget screen) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => screen));

void message(BuildContext context, String value) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(value)));
}

Future<void> runAction(
  BuildContext context,
  FutureOr<void> Function() action, [
  String? success,
]) async {
  try {
    await action();
    if (context.mounted && success != null) message(context, success);
  } on VertexException catch (error) {
    if (context.mounted) message(context, error.message);
  }
}

Future<bool> confirmAction(
  BuildContext context,
  String title,
  String body,
  String action,
) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.height = 36});
  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/branding/vertex-lockup.png',
    height: height,
    fit: BoxFit.contain,
    semanticLabel: 'VERTEX',
  );
}

class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.children,
    this.maxWidth = 1120,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 32),
  });
  final List<Widget> children;
  final double maxWidth;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.title,
    required this.children,
    this.maxWidth = 720,
  });
  final String title;
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      top: false,
      child: PageBody(maxWidth: maxWidth, children: children),
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.caption, this.action});
  final String title;
  final String? caption;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            if (caption != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(caption!, style: const TextStyle(color: muted)),
              ),
          ],
        ),
      ),
      if (action != null) ...[const SizedBox(width: 8), action!],
    ],
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });
  final IconData icon;
  final String title, body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: softGreen,
            foregroundColor: brandGreen,
            child: Icon(icon),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    ),
  );
}

class Tag extends StatelessWidget {
  const Tag(
    this.label, {
    super.key,
    this.color = softGreen,
    this.foreground = brandGreen,
    this.icon,
  });
  final String label;
  final Color color, foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: foreground,
            ),
          ),
        ),
      ],
    ),
  );
}

IconData sportIcon(Sport sport) =>
    sport == Sport.football ? Icons.sports_soccer : Icons.sports_tennis;

const amenityIcons = <String, IconData>{
  'Parking': Icons.local_parking,
  'Changing Rooms': Icons.checkroom_outlined,
  'Restrooms': Icons.wc_outlined,
  'Showers': Icons.shower_outlined,
  'Cafeteria': Icons.local_cafe_outlined,
  'Wi-Fi': Icons.wifi,
  'Seating Area': Icons.chair_outlined,
  'Lockers': Icons.lock_outline,
  'Drinking Water': Icons.water_drop_outlined,
  'Floodlights': Icons.light_mode_outlined,
};

IconData amenityIcon(String label) =>
    amenityIcons[label] ?? Icons.check_circle_outline;

class VenueImage extends StatelessWidget {
  const VenueImage({super.key, required this.photo, required this.sport});
  final FieldPhoto? photo;
  final Sport sport;

  @override
  Widget build(BuildContext context) {
    final fallback = Semantics(
      image: true,
      label: '${sport.label} photo unavailable',
      child: Container(
        color: sport == Sport.football ? deepGreen : brandGreen,
        alignment: Alignment.center,
        child: LayoutBuilder(
          builder: (_, bounds) => Icon(
            sportIcon(sport),
            color: white,
            size: bounds.biggest.shortestSide.clamp(0, 54).toDouble() * .7,
          ),
        ),
      ),
    );
    if (photo?.asset case final path?) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    if (photo?.bytes case final bytes?) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return fallback;
  }
}

class DepositTerms extends StatelessWidget {
  const DepositTerms({
    super.key,
    required this.deposit,
    this.deadline,
    this.estimate,
  });
  final Deposit? deposit;
  final DateTime? deadline, estimate;

  @override
  Widget build(BuildContext context) {
    final terms = deposit;
    final expires = deadline;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: softGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            terms == null
                ? 'No deposit required'
                : 'Venue deposit · ${money(terms.amount)}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (terms != null) ...[
            const SizedBox(height: 4),
            Text('Payment contact  ${terms.contact}\n${terms.instructions}'),
            Text(
              expires == null
                  ? 'Due ${terms.window.inMinutes} minutes after confirmation.'
                  : 'Due ${dateLabel(expires)}, ${timeLabel(expires)} Egypt time.',
            ),
            if (estimate case final expected?)
              Text(
                'If confirmed now, due ${dateLabel(expected)}, ${timeLabel(expected)} Egypt time.',
              ),
            const SizedBox(height: 5),
            const Text(
              'Arrange payment directly with the venue outside VERTEX.',
              style: TextStyle(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}
