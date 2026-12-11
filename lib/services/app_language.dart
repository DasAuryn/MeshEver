import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class LanguagePreferences {
  Future<String?> load();
  Future<void> save(String? language);
}

class MemoryLanguagePreferences implements LanguagePreferences {
  String? value;
  @override
  Future<String?> load() async => value;
  @override
  Future<void> save(String? language) async {
    value = language;
  }
}

class SharedLanguagePreferences implements LanguagePreferences {
  SharedLanguagePreferences({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();
  final SharedPreferencesAsync _preferences;
  static const storageKey = 'meshEver.language.v1';
  @override
  Future<String?> load() async {
    try {
      return await _preferences.getString(storageKey);
    } on TypeError {
      return null;
    }
  }

  @override
  Future<void> save(String? language) async {
    if (language == null) {
      await _preferences.remove(storageKey);
    } else {
      await _preferences.setString(storageKey, language);
    }
  }
}

class AppLanguage extends ChangeNotifier {
  AppLanguage({LanguagePreferences? preferences})
    : _preferences = preferences ?? MemoryLanguagePreferences();
  final LanguagePreferences _preferences;
  static const supported = ['de', 'en', 'fr'];
  String? _code;
  String? _savedCode;
  bool _disposed = false;
  int _generation = 0;
  Future<void> _writes = Future.value();
  String? get code => _code;
  Locale? get locale => _code == null ? null : Locale(_code!);

  Future<void> initialize() async {
    final generation = _generation;
    try {
      final saved = await _preferences.load();
      if (_disposed || generation != _generation) return;
      _code = supported.contains(saved) ? saved : null;
      _savedCode = _code;
      notifyListeners();
    } catch (_) {
      /* System language remains usable if storage is unavailable. */
    }
  }

  Future<void> select(String? code) async {
    if (_disposed || (code != null && !supported.contains(code))) return;
    final generation = ++_generation;
    _code = code;
    notifyListeners();
    final write = _writes.then((_) async {
      await _preferences.save(code);
      _savedCode = code;
    });
    _writes = write.catchError((Object _) {});
    try {
      await write;
    } catch (_) {
      if (!_disposed && generation == _generation) {
        // A previous visible choice may itself still have been waiting for a
        // failed write. Roll back to the last completed save, not that draft.
        _code = _savedCode;
        notifyListeners();
      }
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
