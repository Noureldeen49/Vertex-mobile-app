import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/theme_storage.dart';

// Core VERTEX brand palette (Light Mode).
const brandGreen = Color(0xFF146442);
const brandLime = Color(0xFFD2F45A);
const deepGreen = Color(0xFF12281F);
const softGreen = Color(0xFFE9F5E8);
const surfaceGreen = Color(0xFFEEF3ED);
const ink = Color(0xFF18211B);
const paper = Color(0xFFF8FAF7);
const muted = Color(0xFF57655D);
const navigationInk = Color(0xFF45554C);
const placeholderInk = Color(0xFF607267);
const line = Color(0xFFCBDACC);
const white = Color(0xFFFFFFFF);

// Harmonized VERTEX Dark Mode palette.
const darkPaper = Color(0xFF0D1511);
const darkSurface = Color(0xFF14201A);
const darkElevated = Color(0xFF1A2A22);
const darkSoftGreen = Color(0xFF1B3527);
const darkLine = Color(0xFF2B4236);
const darkInk = Color(0xFFF0F5F1);
const darkMuted = Color(0xFFA9BEB2);
const darkPlaceholderInk = Color(0xFF8AA194);
const darkPrimary = Color(0xFF278B5F);
const darkError = Color(0xFFFF8A80);

/// Centralized theme state shared across Player, Field Owner, Admin, and Auth.
class ThemeController extends ChangeNotifier {
  ThemeController({
    ThemeMode initialMode = ThemeMode.light,
    Future<String?> Function()? reader,
    Future<void> Function(String)? writer,
  }) : _mode = initialMode,
       _reader = reader ?? readStoredThemeMode,
       _writer = writer ?? saveStoredThemeMode;

  ThemeMode _mode;
  final Future<String?> Function() _reader;
  final Future<void> Function(String) _writer;

  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;

  Future<void> load() async {
    final stored = await _reader();
    final next = stored == 'dark'
        ? ThemeMode.dark
        : stored == 'light'
        ? ThemeMode.light
        : null;
    if (next != null && next != _mode) {
      _mode = next;
      notifyListeners();
    }
  }

  void setMode(ThemeMode next) {
    if (next == _mode) return;
    _mode = next;
    notifyListeners();
    unawaited(_writer(next == ThemeMode.dark ? 'dark' : 'light'));
  }

  void toggle() => setMode(isDark ? ThemeMode.light : ThemeMode.dark);
}

class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThemeScope>()?.notifier;

  static ThemeController of(BuildContext context) =>
      maybeOf(context) ?? (throw StateError('ThemeScope not found in tree.'));
}

extension VertexPalette on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get vxPaper => isDark ? darkPaper : paper;
  Color get vxSurface => isDark ? darkSurface : white;
  Color get vxSoftGreen => isDark ? darkSoftGreen : softGreen;
  Color get vxSurfaceGreen => isDark ? darkElevated : surfaceGreen;
  Color get vxInk => isDark ? darkInk : ink;
  Color get vxMuted => isDark ? darkMuted : muted;
  Color get vxLine => isDark ? darkLine : line;
  Color get vxPrimary => isDark ? darkPrimary : brandGreen;
  Color get vxAccent => isDark ? brandLime : brandGreen;
  Color get vxHeading => isDark ? darkInk : deepGreen;
  Color get vxChipSelectedText => isDark ? brandLime : deepGreen;
  Color get vxAccentBorder => isDark
      ? brandLime.withValues(alpha: 0.45)
      : brandGreen.withValues(alpha: 0.35);
  Color get vxError => isDark ? darkError : Theme.of(this).colorScheme.error;
}

TextTheme _buildTextTheme(TextTheme base, Color color) {
  final text = base.apply(bodyColor: color, displayColor: color);
  return text.copyWith(
    displaySmall: text.displaySmall!.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -1.2,
    ),
    headlineMedium: text.headlineMedium!.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -.8,
    ),
    headlineSmall: text.headlineSmall!.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -.65,
    ),
    titleLarge: text.titleLarge!.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -.45,
    ),
    titleMedium: text.titleMedium!.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -.25,
    ),
  );
}

ThemeData vertexTheme() {
  const scheme = ColorScheme.light(
    primary: brandGreen,
    onPrimary: white,
    primaryContainer: softGreen,
    onPrimaryContainer: deepGreen,
    secondary: brandGreen,
    onSecondary: white,
    secondaryContainer: brandLime,
    onSecondaryContainer: deepGreen,
    tertiary: deepGreen,
    onTertiary: white,
    tertiaryContainer: surfaceGreen,
    onTertiaryContainer: deepGreen,
    surface: white,
    surfaceTint: brandGreen,
    surfaceBright: white,
    surfaceDim: surfaceGreen,
    surfaceContainerLowest: white,
    surfaceContainerLow: paper,
    surfaceContainer: paper,
    surfaceContainerHigh: softGreen,
    surfaceContainerHighest: surfaceGreen,
    onSurface: ink,
    onSurfaceVariant: navigationInk,
    outline: line,
    outlineVariant: line,
    inverseSurface: deepGreen,
    onInverseSurface: white,
    inversePrimary: brandLime,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textTheme: _buildTextTheme(base.textTheme, ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: white,
      foregroundColor: ink,
      surfaceTintColor: white,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: white,
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: white,
      hintStyle: const TextStyle(color: placeholderInk),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: white,
      selectedColor: softGreen,
      secondarySelectedColor: softGreen,
      checkmarkColor: brandGreen,
      labelStyle: base.textTheme.labelLarge!.copyWith(
        color: ink,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: base.textTheme.labelLarge!.copyWith(
        color: deepGreen,
        fontWeight: FontWeight.w700,
      ),
      side: const BorderSide(color: line),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: white,
      modalBackgroundColor: white,
      surfaceTintColor: white,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: white,
      surfaceTintColor: white,
      titleTextStyle: base.textTheme.titleLarge!.copyWith(
        color: ink,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: base.textTheme.bodyMedium!.copyWith(
        color: muted,
        fontSize: 15,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: white,
      indicatorColor: brandLime,
      surfaceTintColor: white,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => base.textTheme.labelMedium!.copyWith(
          color: states.contains(WidgetState.selected) ? ink : navigationInk,
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(color: line),
  );
}

ThemeData vertexDarkTheme() {
  const scheme = ColorScheme.dark(
    primary: darkPrimary,
    onPrimary: white,
    primaryContainer: darkSoftGreen,
    onPrimaryContainer: brandLime,
    secondary: brandLime,
    onSecondary: deepGreen,
    secondaryContainer: brandLime,
    onSecondaryContainer: deepGreen,
    tertiary: darkElevated,
    onTertiary: darkInk,
    tertiaryContainer: darkElevated,
    onTertiaryContainer: darkInk,
    surface: darkSurface,
    surfaceTint: Colors.transparent,
    surfaceBright: darkElevated,
    surfaceDim: darkPaper,
    surfaceContainerLowest: darkPaper,
    surfaceContainerLow: darkSurface,
    surfaceContainer: darkSurface,
    surfaceContainerHigh: darkElevated,
    surfaceContainerHighest: darkElevated,
    onSurface: darkInk,
    onSurfaceVariant: darkMuted,
    outline: darkLine,
    outlineVariant: darkLine,
    error: darkError,
    onError: deepGreen,
    inverseSurface: darkInk,
    onInverseSurface: darkPaper,
    inversePrimary: brandGreen,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
  );
  return base.copyWith(
    scaffoldBackgroundColor: darkPaper,
    textTheme: _buildTextTheme(base.textTheme, darkInk),
    appBarTheme: const AppBarTheme(
      backgroundColor: darkSurface,
      foregroundColor: darkInk,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      iconTheme: IconThemeData(color: darkInk),
    ),
    cardTheme: CardThemeData(
      color: darkSurface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: darkLine),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: brandGreen,
        foregroundColor: white,
        disabledBackgroundColor: darkElevated,
        disabledForegroundColor: darkMuted,
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: brandLime,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: darkLine),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: brandLime,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: darkElevated,
      labelStyle: const TextStyle(color: darkMuted),
      floatingLabelStyle: const TextStyle(
        color: brandLime,
        fontWeight: FontWeight.w700,
      ),
      hintStyle: const TextStyle(color: darkPlaceholderInk),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: darkLine),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: darkLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: brandLime, width: 1.5),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: darkElevated,
      selectedColor: darkSoftGreen,
      secondarySelectedColor: darkSoftGreen,
      checkmarkColor: brandLime,
      iconTheme: const IconThemeData(color: darkInk),
      labelStyle: base.textTheme.labelLarge!.copyWith(
        color: darkInk,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: base.textTheme.labelLarge!.copyWith(
        color: brandLime,
        fontWeight: FontWeight.w700,
      ),
      side: const BorderSide(color: darkLine),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: darkMuted,
      textColor: darkInk,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: darkSurface,
      modalBackgroundColor: darkSurface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: darkLine,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: darkSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: base.textTheme.titleLarge!.copyWith(
        color: darkInk,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: base.textTheme.bodyMedium!.copyWith(
        color: darkMuted,
        fontSize: 15,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: darkLine),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: darkElevated,
      contentTextStyle: const TextStyle(color: darkInk),
      actionTextColor: brandLime,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: darkLine),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? deepGreen : darkMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? brandLime : darkElevated,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? brandLime : darkLine,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: darkSurface,
      indicatorColor: brandLime,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? deepGreen : darkMuted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => base.textTheme.labelMedium!.copyWith(
          color: states.contains(WidgetState.selected) ? darkInk : darkMuted,
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: darkSurface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: darkSoftGreen,
      headerForegroundColor: darkInk,
      todayForegroundColor: const WidgetStatePropertyAll(brandLime),
      dayForegroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? deepGreen : darkInk,
      ),
      dayBackgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? brandLime : null,
      ),
    ),
    timePickerTheme: const TimePickerThemeData(
      backgroundColor: darkSurface,
      dialBackgroundColor: darkElevated,
      hourMinuteColor: darkElevated,
      hourMinuteTextColor: darkInk,
    ),
    dividerTheme: const DividerThemeData(color: darkLine),
  );
}
