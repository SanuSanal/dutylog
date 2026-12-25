import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The logo's navy.
const navy = Color(0xFF27306B);

/// Used for headings only; body text uses the system font.
const displayFont = 'Acme';

ThemeData dutyLogTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final seeded = ColorScheme.fromSeed(seedColor: navy, brightness: brightness);
  final colors = isDark ? seeded : seeded.copyWith(primary: navy);
  final base = ThemeData(colorScheme: colors, useMaterial3: true);
  const rounded = RoundedRectangleBorder(borderRadius: _radius);
  const buttonSize = Size(64, 52);
  const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall
          ?.copyWith(fontFamily: displayFont, height: 1.1),
      headlineSmall:
          base.textTheme.headlineSmall?.copyWith(fontFamily: displayFont),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontFamily: displayFont),
    ),
    appBarTheme: AppBarTheme(
      toolbarHeight: 68,
      backgroundColor: navy,
      foregroundColor: Colors.white,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
      titleTextStyle: const TextStyle(
          fontFamily: displayFont, fontSize: 26, color: Colors.white),
      systemOverlayStyle: barOverlay(Colors.white, brightness),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          minimumSize: buttonSize, shape: rounded, textStyle: buttonText),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerHigh,
      border: const OutlineInputBorder(
          borderRadius: _radius, borderSide: BorderSide.none),
    ),
    snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating, shape: rounded),
  );
}

const _radius = BorderRadius.all(Radius.circular(16));

/// Status bar icons to match [onBar], the colour of the bar's text.
SystemUiOverlayStyle barOverlay(Color onBar, Brightness page) {
  Brightness iconsOn(bool isDark) =>
      isDark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: iconsOn(onBar.computeLuminance() > 0.5),
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: iconsOn(page == Brightness.dark),
  );
}
