import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/services/app_language.dart';

void main() {
  test(
    'selection is restored and system choice removes the override',
    () async {
      final preferences = MemoryLanguagePreferences();
      final first = AppLanguage(preferences: preferences);
      final second = AppLanguage(preferences: preferences);
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await first.select('fr');
      await second.initialize();
      expect(second.locale?.languageCode, 'fr');
      await second.select(null);
      expect(second.locale, isNull);
      expect(await preferences.load(), isNull);
    },
  );

  test(
    'a late disk read cannot replace the language chosen by the user',
    () async {
      final preferences = _DelayedPreferences();
      final language = AppLanguage(preferences: preferences);
      addTearDown(language.dispose);
      final loading = language.initialize();
      await language.select('de');
      preferences.read.complete('fr');
      await loading;
      expect(language.code, 'de');
      expect(preferences.saved, 'de');
    },
  );

  test(
    'writes are ordered and invalid values keep the system default',
    () async {
      final preferences = _DelayedPreferences();
      final language = AppLanguage(preferences: preferences);
      addTearDown(language.dispose);
      preferences.read.complete('zz');
      await language.initialize();
      expect(language.locale, isNull);
      await language.select('zz');
      expect(preferences.writes, isEmpty);
      preferences.writeGate = Completer<void>();
      final first = language.select('de');
      await Future<void>.delayed(Duration.zero);
      final last = language.select('en');
      expect(language.code, 'en');
      expect(preferences.writes, ['de']);
      preferences.writeGate!.complete();
      await Future.wait([first, last]);
      expect(preferences.writes, ['de', 'en']);
      expect(preferences.saved, 'en');
    },
  );

  test(
    'failed save restores previous language and subsequent writes recover',
    () async {
      final preferences = _DelayedPreferences();
      final language = AppLanguage(preferences: preferences);
      addTearDown(language.dispose);
      await language.select('de');
      preferences.fail = true;
      await expectLater(language.select('fr'), throwsStateError);
      expect(language.code, 'de');
      preferences.fail = false;
      await language.select('en');
      expect(language.code, 'en');
      expect(preferences.saved, 'en');
    },
  );
}

class _DelayedPreferences implements LanguagePreferences {
  final read = Completer<String?>();
  Completer<void>? writeGate;
  final writes = <String?>[];
  String? saved;
  bool fail = false;
  @override
  Future<String?> load() => read.future;
  @override
  Future<void> save(String? language) async {
    writes.add(language);
    await writeGate?.future;
    if (fail) throw StateError('storage unavailable');
    saved = language;
  }
}
