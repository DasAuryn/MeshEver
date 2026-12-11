import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/services/app_language.dart';

class _FailedWrites implements LanguagePreferences {
  final first = Completer<void>();
  final second = Completer<void>();
  var writes = 0;
  @override
  Future<String?> load() async => 'de';
  @override
  Future<void> save(String? code) =>
      ++writes == 1 ? first.future : second.future;
}

void main() {
  test(
    'a failed final selection preserves an earlier queued successful save',
    () async {
      final preferences = _FailedWrites();
      final language = AppLanguage(preferences: preferences);
      addTearDown(language.dispose);
      await language.initialize();
      final first = language.select('fr');
      final second = language.select('en');
      final secondFails = expectLater(second, throwsStateError);
      preferences.first.complete();
      await first;
      preferences.second.completeError(StateError('disk unavailable'));
      await secondFails;
      expect(language.code, 'fr');
    },
  );

  test(
    'two failed quick selections return to the last persisted language',
    () async {
      final preferences = _FailedWrites();
      final language = AppLanguage(preferences: preferences);
      addTearDown(language.dispose);
      await language.initialize();
      final first = language.select('fr');
      final firstFails = expectLater(first, throwsStateError);
      final second = language.select('en');
      final secondFails = expectLater(second, throwsStateError);
      preferences.first.completeError(StateError('disk unavailable'));
      await firstFails;
      preferences.second.completeError(StateError('disk unavailable'));
      await secondFails;
      expect(language.code, 'de');
    },
  );
}
