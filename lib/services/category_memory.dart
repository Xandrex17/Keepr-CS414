import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:keepr/models/intelligence.dart';
import 'package:keepr/utils/category_tags.dart';

class LocalCategorySuggestion {
  const LocalCategorySuggestion(this.category, {required this.remembered});
  final String category;
  final bool remembered;
}

/// Exact-description preferences on this device, not classifier training.
class CategoryMemory {
  CategoryMemory({this._preferences});
  final SharedPreferences? _preferences;
  static const storageKey = 'category_memory_v1';
  static const maxEntries = 500;
  static const _meals = {
    'breakfast',
    'lunch',
    'dinner',
    'brunch',
    'snack',
    'snacks',
    'merienda',
    'meryenda',
    'almusal',
    'agahan',
    'tanghalian',
    'hapunan',
  };
  static String _normalize(String description) =>
      stripCategoryTags(description)
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAll(RegExp(r'[.!?]+$'), '')
          .trim();
  Future<SharedPreferences> _prefs() async =>
      _preferences ?? await SharedPreferences.getInstance();
  Map<String, String> _read(SharedPreferences prefs) {
    try {
      final raw = jsonDecode(prefs.getString(storageKey) ?? '{}');
      if (raw is! Map) return {};
      return {
        for (final entry in raw.entries)
          if (entry.key is String &&
              entry.key.length <= 120 &&
              entry.value is String &&
              keeprCategories.contains(entry.value))
            entry.key as String: entry.value as String,
      };
    } catch (_) {
      return {};
    }
  }

  Future<LocalCategorySuggestion?> suggest(String description) async {
    final key = _normalize(description);
    if (key.isEmpty || key.length > 120) return null;
    try {
      final category = _read(await _prefs())[key];
      if (category != null) {
        return LocalCategorySuggestion(category, remembered: true);
      }
    } catch (_) {
      /* Built-in meal suggestions still work. */
    }
    return _meals.contains(key)
        ? const LocalCategorySuggestion('Food', remembered: false)
        : null;
  }

  Future<bool> remember(String description, String category) async {
    final key = _normalize(description);
    if (key.isEmpty ||
        key.length > 120 ||
        !keeprCategories.contains(category)) {
      return false;
    }
    try {
      final prefs = await _prefs();
      final entries = _read(prefs)..remove(key);
      entries[key] = category;
      while (entries.length > maxEntries) {
        entries.remove(entries.keys.first);
      }
      return await prefs.setString(storageKey, jsonEncode(entries));
    } catch (_) {
      return false;
    }
  }
}
