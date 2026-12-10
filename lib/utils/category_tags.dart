import 'package:keepr/models/intelligence.dart';

final _prefix = RegExp(r'^\s*\[([^\]]+)\]\s*');

String? categoryFromName(String name) {
  final category = _prefix.firstMatch(name)?.group(1)?.trim();
  return keeprCategories.contains(category) ? category : null;
}

String stripCategoryTags(String name) {
  var result = name.trim();
  while (_prefix.hasMatch(result)) {
    result = result.replaceFirst(_prefix, '').trimLeft();
  }
  return result.trim();
}

String nameWithCategory(String name, String? category) {
  final description = stripCategoryTags(name);
  if (category == null) return description;
  if (!keeprCategories.contains(category)) throw ArgumentError.value(category);
  return '[$category] $description';
}
