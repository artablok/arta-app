library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// JSON-file localization: one flat JSON per language, `en` is the fallback.
class AppStrings {
  final Map<String, String> _values;
  final String locale;
  const AppStrings(this.locale, this._values);

  String operator [](String key) => _values[key] ?? _enFallback[key] ?? key;

  static const supported = [
    'en',
    'ru',
    'hy',
    'ar',
    'es',
    'fr',
    'pt',
    'zh',
    'hi'
  ];
  static const rtlLocales = {'ar'};
  static Map<String, String> _enFallback = {};

  /// Test helper: build an instance from a raw map (unit tests have no
  /// asset bundle).
  factory AppStrings.forTesting(String locale, Map<String, String> values) {
    return AppStrings(locale, values);
  }

  static Future<AppStrings> load(String locale) async {
    final normalized = supported.contains(locale) ? locale : 'en';
    final en = await _loadJson('en');
    _enFallback = en;
    final values =
        normalized == 'en' ? en : {...en, ...await _loadJson(normalized)};
    return AppStrings(normalized, values);
  }

  static Future<Map<String, String>> _loadJson(String lang) async {
    final raw = await rootBundle.loadString('assets/i18n/$lang.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, v.toString()));
  }

  static bool isRtl(String locale) => rtlLocales.contains(locale);
}
