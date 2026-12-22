import 'package:material_ui/material_ui.dart';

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
  final text = base.textTheme.apply(bodyColor: ink, displayColor: ink);
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textTheme: text.copyWith(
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
    ),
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
      side: const BorderSide(color: line),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: white,
      modalBackgroundColor: white,
      surfaceTintColor: white,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      height: 68,
      backgroundColor: white,
      indicatorColor: brandLime,
      surfaceTintColor: white,
    ),
  );
}
