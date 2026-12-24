import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:arta_app/core/i18n/app_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppStrings> load(String locale) async {
    Map<String, String> read(String lang) {
      final raw = File('assets/i18n/$lang.json').readAsStringSync();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    }

    final en = read('en');
    if (locale == 'en' || !AppStrings.supported.contains(locale)) {
      return AppStrings.forTesting('en', en);
    }
    return AppStrings.forTesting(locale, {...en, ...read(locale)});
  }

  test('en loads and resolves keys', () async {
    final s = await load('en');
    expect(s['welcomeTitle'], isNotEmpty);
    expect(s['wroteDown'], isNotEmpty);
    expect(s['missingKey'], 'missingKey');
  });

  test('ru overrides and falls back to en', () async {
    final s = await load('ru');
    expect(s['createWallet'], contains('24'));
    expect(s['welcomeTitle'], isNotEmpty);
  });

  test('unsupported locale falls back to en', () async {
    final s = await load('xx');
    expect(s.locale, 'en');
  });

  test('AR is marked RTL', () {
    expect(AppStrings.isRtl('ar'), isTrue);
    expect(AppStrings.isRtl('en'), isFalse);
  });
}
