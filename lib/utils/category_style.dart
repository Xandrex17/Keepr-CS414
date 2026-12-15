import 'package:flutter/material.dart';

/// Icon and accent color for each Keepr category, shared by Smart Tag,
/// manual category chips and expense rows.
class CategoryStyle {
  const CategoryStyle(this.icon, this.color);
  final IconData icon;
  final Color color;
}

const _styles = <String, CategoryStyle>{
  'Food': CategoryStyle(Icons.restaurant_rounded, Color(0xFFEF6C00)),
  'Utilities & Housing': CategoryStyle(Icons.bolt_rounded, Color(0xFF00897B)),
  'Transport': CategoryStyle(Icons.directions_bus_rounded, Color(0xFF1E88E5)),
  'Communication': CategoryStyle(Icons.wifi_rounded, Color(0xFF5E35B1)),
  'Health': CategoryStyle(Icons.medical_services_rounded, Color(0xFFE53935)),
  'Education': CategoryStyle(Icons.school_rounded, Color(0xFF3949AB)),
  'Shopping & Clothing': CategoryStyle(
    Icons.shopping_bag_rounded,
    Color(0xFFD81B60),
  ),
  'Entertainment': CategoryStyle(Icons.movie_rounded, Color(0xFF8E24AA)),
  'Personal Care': CategoryStyle(Icons.spa_rounded, Color(0xFF00ACC1)),
  'Others': CategoryStyle(Icons.category_rounded, Color(0xFF757575)),
};

const _fallback = CategoryStyle(Icons.receipt_long_rounded, Color(0xFF757575));

CategoryStyle categoryStyle(String? category) => _styles[category] ?? _fallback;
