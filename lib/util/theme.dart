import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The logo's navy.
const _navy = Color(0xFF27306B);

/// Used for headings only; body text uses the system font.
const displayFont = 'Acme';

ThemeData dutyLogTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final seeded = ColorScheme.fromSeed(seedColor: _navy, brightness: brightness);
  final colors = isDark ? seeded : seeded.copyWith(primary: _navy);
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
      backgroundColor: colors.surface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: displayFont, fontSize: 24, color: colors.onSurface),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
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
