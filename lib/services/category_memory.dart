import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:keepr/models/intelligence.dart';
import 'package:keepr/utils/category_tags.dart';

class LocalCategorySuggestion {
  const LocalCategorySuggestion(
    this.category, {
    required this.remembered,
    this.meal = false,
  });
  final String category;

  /// The user's own saved choice for this exact description.
  final bool remembered;

  /// A built-in meal name (Breakfast, Hapunan...). When neither [remembered]
  /// nor [meal], it is a built-in common Philippine expense name.
  final bool meal;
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

  /// Whole descriptions that clearly name one category in the Philippines:
  /// billers, telcos, transit cards, fares, subscriptions and everyday items.
  /// Exact matches only, after the same normalization as saved choices; no
  /// substring rules. Names whose category depends on team rules (water
  /// refill, pet food, laundry, PhilHealth/SSS/Pag-IBIG, maintenance, a bare
  /// "load" or "gas") are deliberately left out.
  static const commonNames = <String, String>{
    // Food
    'tapsilog': 'Food',
    'longsilog': 'Food',
    'tocilog': 'Food',
    'silog': 'Food',
    'lugaw': 'Food',
    'pandesal': 'Food',
    'ulam': 'Food',
    'bigas': 'Food',
    'rice': 'Food',
    'softdrinks': 'Food',
    'milk tea': 'Food',
    'milktea': 'Food',
    'kape': 'Food',
    'coffee': 'Food',
    'groceries': 'Food',
    'grocery': 'Food',
    'jollibee': 'Food',
    'mcdo': 'Food',
    'mcdonalds': 'Food',
    "mcdonald's": 'Food',
    'chowking': 'Food',
    'mang inasal': 'Food',
    'kfc': 'Food',
    'greenwich': 'Food',
    'shakeys': 'Food',
    "shakey's": 'Food',
    'starbucks': 'Food',
    'foodpanda': 'Food',
    'grabfood': 'Food',
    'samgyup': 'Food',
    'samgyupsal': 'Food',
    // Utilities & Housing
    'meralco': 'Utilities & Housing',
    'meralco bill': 'Utilities & Housing',
    'maynilad': 'Utilities & Housing',
    'maynilad bill': 'Utilities & Housing',
    'manila water': 'Utilities & Housing',
    'manila water bill': 'Utilities & Housing',
    'batelec': 'Utilities & Housing',
    'batelec bill': 'Utilities & Housing',
    'veco': 'Utilities & Housing',
    'veco bill': 'Utilities & Housing',
    'davao light': 'Utilities & Housing',
    'kuryente': 'Utilities & Housing',
    'kuryente bill': 'Utilities & Housing',
    'electric bill': 'Utilities & Housing',
    'electricity bill': 'Utilities & Housing',
    'water bill': 'Utilities & Housing',
    'tubig bill': 'Utilities & Housing',
    'upa': 'Utilities & Housing',
    'renta': 'Utilities & Housing',
    'rent': 'Utilities & Housing',
    'house rent': 'Utilities & Housing',
    'dorm rent': 'Utilities & Housing',
    'boarding house': 'Utilities & Housing',
    'lpg': 'Utilities & Housing',
    'lpg refill': 'Utilities & Housing',
    'gasul': 'Utilities & Housing',
    // Communication
    'globe load': 'Communication',
    'smart load': 'Communication',
    'tnt load': 'Communication',
    'tm load': 'Communication',
    'dito load': 'Communication',
    'gomo': 'Communication',
    'pldt': 'Communication',
    'pldt bill': 'Communication',
    'converge': 'Communication',
    'converge bill': 'Communication',
    'globe at home': 'Communication',
    'globe postpaid': 'Communication',
    'smart postpaid': 'Communication',
    'wifi bill': 'Communication',
    'internet bill': 'Communication',
    'mobile data': 'Communication',
    // Transport
    'beep': 'Transport',
    'beep load': 'Transport',
    'beep card': 'Transport',
    'beep card load': 'Transport',
    'mrt': 'Transport',
    'mrt fare': 'Transport',
    'lrt': 'Transport',
    'lrt fare': 'Transport',
    'autosweep': 'Transport',
    'autosweep load': 'Transport',
    'easytrip': 'Transport',
    'easytrip load': 'Transport',
    'rfid load': 'Transport',
    'jeep': 'Transport',
    'jeepney': 'Transport',
    'jeep fare': 'Transport',
    'tricycle': 'Transport',
    'trike': 'Transport',
    'pamasahe': 'Transport',
    'fare': 'Transport',
    'angkas': 'Transport',
    'joyride': 'Transport',
    'grab car': 'Transport',
    'grabcar': 'Transport',
    'taxi': 'Transport',
    'uv express': 'Transport',
    'bus fare': 'Transport',
    'toll': 'Transport',
    'toll fee': 'Transport',
    'parking': 'Transport',
    'parking fee': 'Transport',
    'gasolina': 'Transport',
    'diesel': 'Transport',
    // Health
    'biogesic': 'Health',
    'neozep': 'Health',
    'bioflu': 'Health',
    'paracetamol': 'Health',
    'gamot': 'Health',
    'medicine': 'Health',
    'mercury drug': 'Health',
    'generika': 'Health',
    'check up': 'Health',
    'checkup': 'Health',
    'dentist': 'Health',
    'vitamins': 'Health',
    // Education
    'tuition': 'Education',
    'tuition fee': 'Education',
    'enrollment fee': 'Education',
    'lab fee': 'Education',
    'school fee': 'Education',
    'yearbook fee': 'Education',
    'school supplies': 'Education',
    'photocopy': 'Education',
    'xerox': 'Education',
    'bond paper': 'Education',
    // Shopping & Clothing
    'ukay ukay': 'Shopping & Clothing',
    'ukay-ukay': 'Shopping & Clothing',
    'damit': 'Shopping & Clothing',
    'sapatos': 'Shopping & Clothing',
    'tsinelas': 'Shopping & Clothing',
    'uniqlo': 'Shopping & Clothing',
    'penshoppe': 'Shopping & Clothing',
    // Entertainment
    'netflix': 'Entertainment',
    'netflix subscription': 'Entertainment',
    'spotify': 'Entertainment',
    'spotify premium': 'Entertainment',
    'youtube premium': 'Entertainment',
    'disney+': 'Entertainment',
    'disney plus': 'Entertainment',
    'hbo go': 'Entertainment',
    'viu': 'Entertainment',
    'vivamax': 'Entertainment',
    'prime video': 'Entertainment',
    'apple music': 'Entertainment',
    'steam': 'Entertainment',
    'mobile legends': 'Entertainment',
    'ml diamonds': 'Entertainment',
    'genshin': 'Entertainment',
    'cinema': 'Entertainment',
    'sine': 'Entertainment',
    'movie': 'Entertainment',
    'movie ticket': 'Entertainment',
    'videoke': 'Entertainment',
    'karaoke': 'Entertainment',
    // Personal Care
    'haircut': 'Personal Care',
    'gupit': 'Personal Care',
    'barber': 'Personal Care',
    'barbershop': 'Personal Care',
    'salon': 'Personal Care',
    'shampoo': 'Personal Care',
    'sabon': 'Personal Care',
    'toothpaste': 'Personal Care',
    'deodorant': 'Personal Care',
    'lotion': 'Personal Care',
    'skincare': 'Personal Care',
    'pabango': 'Personal Care',
    'facial wash': 'Personal Care',
    // Others
    'abuloy': 'Others',
    'donation': 'Others',
    'tithes': 'Others',
    'regalo': 'Others',
    'gift': 'Others',
    'padala': 'Others',
    'insurance': 'Others',
    'bank fee': 'Others',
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
    if (_meals.contains(key)) {
      return const LocalCategorySuggestion(
        'Food',
        remembered: false,
        meal: true,
      );
    }
    final common = commonNames[key];
    return common == null
        ? null
        : LocalCategorySuggestion(common, remembered: false);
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
