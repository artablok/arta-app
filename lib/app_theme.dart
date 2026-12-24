library;

// Flutter 3.50 deprecates material in favor of material_ui; migration is
// out of scope for stage 1.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'core/i18n/app_strings.dart';

/// Warm light theme, matching artaquantum.com: cream background, graphite
/// text, one orange accent.
class AppTheme {
  static const cream = Color(0xFFFAF7F1);
  static const graphite = Color(0xFF1C1917);
  static const orange = Color(0xFFEA580C);
  static const cardBorder = Color(0xFFE7E0D2);

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: orange,
          brightness: Brightness.light,
          primary: orange,
          surface: cream,
        ),
        scaffoldBackgroundColor: cream,
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            fontWeight: FontWeight.w800,
            color: graphite,
            letterSpacing: -0.5,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: cardBorder),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: orange,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
        ),
      );
}

/// Exposes localized strings down the widget tree.
class StringsScope extends InheritedWidget {
  final AppStrings strings;
  const StringsScope({super.key, required this.strings, required super.child});

  static AppStrings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StringsScope>()!.strings;

  @override
  bool updateShouldNotify(StringsScope oldWidget) =>
      strings.locale != oldWidget.strings.locale;
}
