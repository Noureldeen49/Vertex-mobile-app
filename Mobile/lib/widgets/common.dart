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
  const Brand({super.key, this.height = 36, this.onDark = false});
  final double height;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final useDark = onDark || context.isDark;
    return Image.asset(
      useDark
          ? 'assets/branding/vertex-lockup-dark.png'
          : 'assets/branding/vertex-lockup.png',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'VERTEX',
    );
  }
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final controller = ThemeScope.maybeOf(context);
    final dark = controller?.isDark ?? context.isDark;
    return IconButton(
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
      onPressed: controller?.toggle,
      icon: Icon(
        dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        color: color,
      ),
    );
  }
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
                child: Text(caption!, style: TextStyle(color: context.vxMuted)),
              ),
          ],
        ),
      ),
      if (action != null) ...[const SizedBox(width: 8), action!],
    ],
  );
}

class BrandedLoadingScreen extends StatelessWidget {
  const BrandedLoadingScreen({super.key, this.label});
  final String? label;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.vxPaper,
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Brand(height: 45),
            const SizedBox(height: 22),
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: context.vxAccent,
              ),
            ),
            if (label case final text?) ...[
              const SizedBox(height: 14),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.vxMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.label = 'Loading…'});
  final String label;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: context.vxAccent,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.vxMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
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
            backgroundColor: context.vxSoftGreen,
            foregroundColor: context.vxAccent,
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
            style: TextStyle(color: context.vxMuted),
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
    this.color,
    this.foreground,
    this.icon,
  });
  final String label;
  final Color? color, foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bg = color ?? context.vxSoftGreen;
    final fg = foreground ?? context.vxAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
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
  const VenueImage({
    super.key,
    required this.photo,
    required this.sport,
    this.fit = BoxFit.cover,
    this.backgroundColor,
  });
  final FieldPhoto? photo;
  final Sport sport;
  final BoxFit fit;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final backdrop =
        backgroundColor ?? (sport == Sport.football ? deepGreen : brandGreen);
    final fallback = Semantics(
      image: true,
      label: '${sport.label} photo unavailable',
      child: Container(
        color: backdrop,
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
    Widget wrap(Widget child) => ColoredBox(color: backdrop, child: child);
    if (photo?.asset case final path?) {
      return wrap(
        Image.asset(
          path,
          fit: fit,
          gaplessPlayback: true,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback,
        ),
      );
    }
    if (photo?.bytes case final bytes?) {
      return wrap(
        Image.memory(
          bytes,
          fit: fit,
          gaplessPlayback: true,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback,
        ),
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
    this.showExternalPaymentNote = true,
  });
  final Deposit? deposit;
  final DateTime? deadline, estimate;
  final bool showExternalPaymentNote;

  @override
  Widget build(BuildContext context) {
    final terms = deposit;
    final expires = deadline;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.vxSoftGreen,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: context.isDark
              ? brandLime.withValues(alpha: 0.25)
              : brandGreen.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (context.isDark ? brandLime : brandGreen).withValues(
                alpha: 0.14,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.payments_outlined,
              size: 20,
              color: context.vxAccent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  terms == null
                      ? 'No deposit required'
                      : 'Venue deposit · ${money(terms.amount)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: context.vxHeading,
                    fontSize: 15,
                  ),
                ),
                if (terms != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Payment contact  ${terms.contact}\n${terms.instructions}',
                    style: TextStyle(color: context.vxInk, height: 1.35),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    expires == null
                        ? 'Due ${terms.window.inMinutes} minutes after confirmation.'
                        : 'Due ${dateLabel(expires)}, ${timeLabel(expires)} Egypt time.',
                    style: TextStyle(
                      color: context.vxMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (estimate case final expected?)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'If confirmed now, due ${dateLabel(expected)}, ${timeLabel(expected)} Egypt time.',
                        style: TextStyle(color: context.vxMuted),
                      ),
                    ),
                  if (showExternalPaymentNote) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Arrange payment directly with the venue outside VERTEX.',
                      style: TextStyle(color: context.vxMuted),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
