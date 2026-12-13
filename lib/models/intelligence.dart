/// Shared labels used by the classifier and PSA-backed API.
const keeprCategories = [
  'Food',
  'Utilities & Housing',
  'Transport',
  'Communication',
  'Health',
  'Education',
  'Shopping & Clothing',
  'Entertainment',
  'Personal Care',
  'Others',
];

enum PredictionAction { suggest, chooseCategory, manual }

class AiPredictionResult {
  const AiPredictionResult({
    required this.category,
    required this.action,
    required this.confidence,
    required this.isAnomaly,
    required this.alert,
    required this.deploymentEnabled,
    required this.anomalyDetectionEnabled,
    required this.releaseStage,
    required this.requiresConfirmation,
    required this.confidenceKind,
  });

  final String? category;
  final PredictionAction action;

  /// Informational model score, not a calibrated probability of correctness.
  final double confidence;
  final bool isAnomaly;
  final String? alert;
  final bool deploymentEnabled;
  final bool anomalyDetectionEnabled;
  final String releaseStage;
  final bool requiresConfirmation;
  final String confidenceKind;

  factory AiPredictionResult.fromJson(Map<String, dynamic> json) {
    final action = switch (_text(json, 'action')) {
      'suggest' => PredictionAction.suggest,
      'choose_category' => PredictionAction.chooseCategory,
      'manual' => PredictionAction.manual,
      _ => throw const FormatException('Unknown prediction action'),
    };
    final category = _optionalText(json, 'category');
    if (action == PredictionAction.chooseCategory
        ? category != null
        : !keeprCategories.contains(category)) {
      throw const FormatException('Category does not match prediction action');
    }
    final confidence = _number(json, 'confidence');
    final confirmation = _boolean(json, 'requires_confirmation');
    final deployment = _boolean(json, 'deployment_enabled');
    final confidenceKind = _text(json, 'confidence_kind');
    if (!const ['model_score', 'manual_choice'].contains(confidenceKind) ||
        (action == PredictionAction.suggest && !deployment)) {
      throw const FormatException('Inconsistent prediction metadata');
    }
    if (confidence < 0 ||
        confidence > 1 ||
        (action == PredictionAction.suggest && !confirmation)) {
      throw const FormatException('Unsafe suggestion or invalid confidence');
    }
    final anomaly = _boolean(json, 'is_anomaly');
    final alert = _optionalText(json, 'alert');
    final enabled = _boolean(json, 'anomaly_detection_enabled');
    if (anomaly && (!enabled || alert == null)) {
      throw const FormatException('Incomplete anomaly warning');
    }
    return AiPredictionResult(
      category: category,
      action: action,
      confidence: confidence,
      isAnomaly: anomaly,
      alert: alert,
      deploymentEnabled: deployment,
      anomalyDetectionEnabled: enabled,
      releaseStage: _text(json, 'release_stage'),
      requiresConfirmation: confirmation,
      confidenceKind: confidenceKind,
    );
  }
}

class CategoryBenchmarkItem {
  const CategoryBenchmarkItem({
    required this.category,
    required this.userSpendPhp,
    required this.userSharePct,
    required this.psaBenchmarkPct,
    required this.variancePct,
  });

  final String category;
  final double userSpendPhp;
  final double userSharePct;
  final double psaBenchmarkPct;
  final double variancePct;

  factory CategoryBenchmarkItem.fromJson(Map<String, dynamic> json) {
    final category = _text(json, 'category');
    if (!keeprCategories.contains(category)) {
      throw const FormatException('Unknown benchmark category');
    }
    return CategoryBenchmarkItem(
      category: category,
      userSpendPhp: _nonnegative(json, 'user_spend_php'),
      userSharePct: _nonnegative(json, 'user_share_pct'),
      psaBenchmarkPct: _nonnegative(json, 'psa_benchmark_pct'),
      variancePct: _number(json, 'variance_pct'),
    );
  }
}

class MacroBenchmark {
  const MacroBenchmark({
    required this.inflationPct,
    required this.year,
    required this.isCachedFallback,
  });
  final double inflationPct;
  final int year;
  final bool isCachedFallback;

  factory MacroBenchmark.fromJson(Map<String, dynamic> json) {
    final year = _number(json, 'cpi_year');
    if (year != year.truncateToDouble()) {
      throw const FormatException('Invalid CPI year');
    }
    return MacroBenchmark(
      inflationPct: _number(json, 'ph_cpi_inflation_pct'),
      year: year.toInt(),
      isCachedFallback: _boolean(json, 'is_cached_fallback'),
    );
  }
}

enum InsightsSource { live, datasetFallback }

class InsightsResult {
  const InsightsResult({
    required this.source,
    required this.region,
    required this.decile,
    required this.totalExpensePhp,
    required this.totalIncomePhp,
    required this.topCategory,
    required this.categoryComparison,
    required this.inflationErosionPhp,
    required this.realValuePhp,
    required this.macro,
  });

  final InsightsSource source;
  final String region;
  final String decile;
  final double totalExpensePhp;
  final double totalIncomePhp;
  final String topCategory;
  final List<CategoryBenchmarkItem> categoryComparison;
  final double inflationErosionPhp;
  final double realValuePhp;
  final MacroBenchmark macro;

  factory InsightsResult.fromJson(Map<String, dynamic> json) {
    final source = switch (_text(json, 'source')) {
      'live' => InsightsSource.live,
      'dataset_fallback' => InsightsSource.datasetFallback,
      _ => throw const FormatException('Unknown insights source'),
    };
    final comparison = json['category_comparison'];
    final macro = json['macro'];
    if (comparison is! List || macro is! Map<String, dynamic>) {
      throw const FormatException('Missing benchmark or macro data');
    }
    final categories = <CategoryBenchmarkItem>[];
    for (final item in comparison) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid benchmark item');
      }
      categories.add(CategoryBenchmarkItem.fromJson(item));
    }
    final top = _text(json, 'top_category');
    if (!keeprCategories.contains(top)) {
      throw const FormatException('Invalid top category');
    }
    return InsightsResult(
      source: source,
      region: _text(json, 'region'),
      decile: _text(json, 'decile'),
      totalExpensePhp: _nonnegative(json, 'total_expense_php'),
      totalIncomePhp: _nonnegative(json, 'total_income_php'),
      topCategory: top,
      categoryComparison: List.unmodifiable(categories),
      inflationErosionPhp: _number(json, 'inflation_erosion_php'),
      realValuePhp: _nonnegative(json, 'real_value_php'),
      macro: MacroBenchmark.fromJson(macro),
    );
  }
}

/// PSA FIES locations and income deciles from GET /api/ds/locations.
/// Values are canonical API identifiers and are sent back unchanged.
class LocationCatalog {
  const LocationCatalog({
    required this.defaultRegion,
    required this.defaultDecile,
    required this.locations,
    required this.incomeDeciles,
  });

  static const maxLocations = 1000;
  static const maxDeciles = 32;

  final String defaultRegion;
  final String defaultDecile;
  final List<String> locations;
  final List<String> incomeDeciles;

  factory LocationCatalog.fromJson(Map<String, dynamic> json) {
    final locations = _uniqueTexts(json, 'locations', maxLocations);
    final deciles = _uniqueTexts(json, 'income_deciles', maxDeciles);
    final count = _number(json, 'count');
    if (count != locations.length) {
      throw const FormatException('Location count does not match the list');
    }
    final region = _text(json, 'default_region');
    final decile = _text(json, 'default_decile');
    if (!locations.contains(region) || !deciles.contains(decile)) {
      throw const FormatException('Catalog defaults are not in their lists');
    }
    return LocationCatalog(
      defaultRegion: region,
      defaultDecile: decile,
      locations: List.unmodifiable(locations),
      incomeDeciles: List.unmodifiable(deciles),
    );
  }
}

List<String> _uniqueTexts(Map<String, dynamic> json, String key, int max) {
  final value = json[key];
  if (value is! List || value.isEmpty || value.length > max) {
    throw FormatException('Invalid $key');
  }
  final items = <String>[];
  for (final item in value) {
    if (item is! String || item.trim().isEmpty) {
      throw FormatException('Invalid entry in $key');
    }
    items.add(item);
  }
  if (items.toSet().length != items.length) {
    throw FormatException('Duplicate entry in $key');
  }
  return items;
}

String _text(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Invalid $key');
  }
  return value;
}

String? _optionalText(Map<String, dynamic> json, String key) =>
    json[key] == null ? null : _text(json, key);

bool _boolean(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! bool) throw FormatException('Invalid $key');
  return value;
}

double _number(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! num || !value.isFinite) throw FormatException('Invalid $key');
  return value.toDouble();
}

double _nonnegative(Map<String, dynamic> json, String key) {
  final value = _number(json, key);
  if (value < 0) throw FormatException('Negative $key');
  return value;
}
