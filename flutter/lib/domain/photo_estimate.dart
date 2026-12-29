import 'dart:convert';

import 'nutrition.dart';

/// One food recognised in a meal photo; [per100] is per 100 g.
class EstimatedFood {
  const EstimatedFood(this.name, this.grams, this.per100);

  final String name;
  final double grams;
  final NutritionFacts per100;
}

/// Reads the answer pasted back from the assistant: a JSON list, possibly surrounded by prose.
/// The first bracketed list that holds a usable food wins; other brackets in the prose are skipped.
List<EstimatedFood> parsePhotoEstimate(String answer) {
  for (var i = 0; i < answer.length; i++) {
    if (answer[i] != '[') continue;
    final foods = _foods(answer, i);
    if (foods.isNotEmpty) return foods;
  }
  return const [];
}

List<EstimatedFood> _foods(String answer, int start) {
  final end = _closing(answer, start);
  if (end == null) return const [];
  Object? list;
  try {
    list = jsonDecode(answer.substring(start, end + 1));
  } on FormatException {
    return const [];
  }
  if (list is! List) return const [];
  return [for (final item in list.whereType<Map<String, dynamic>>()) ?_food(item)];
}

/// Index of the bracket closing the one at [start], ignoring brackets inside strings.
int? _closing(String text, int start) {
  var depth = 0;
  var quoted = false;
  var escaped = false;
  for (var i = start; i < text.length; i++) {
    final c = text[i];
    if (escaped) {
      escaped = false;
    } else if (quoted) {
      if (c == r'\') {
        escaped = true;
      } else if (c == '"') {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == '[') {
      depth++;
    } else if (c == ']') {
      if (--depth == 0) return i;
    }
  }
  return null;
}

EstimatedFood? _food(Map<String, dynamic> item) {
  double? number(String key, double max) {
    final raw = item[key];
    final value = switch (raw) {
      num() => raw.toDouble(),
      String() => double.tryParse(raw),
      _ => null,
    };
    return value != null && value >= 0 && value <= max ? value : null;
  }

  final rawName = item['name'];
  final name = rawName is String ? rawName.trim() : '';
  if (name.isEmpty) return null;
  final grams = number('grams', 10000);
  if (grams == null || grams <= 0) return null;
  final protein = number('protein_100g', 100);
  final carbs = number('carbs_100g', 100);
  final fat = number('fat_100g', 100);
  // More than 100 g of macros in 100 g of food cannot be right.
  if ((protein ?? 0) + (carbs ?? 0) + (fat ?? 0) > 100.5) return null;
  return EstimatedFood(
    name,
    grams,
    NutritionFacts(energyKcal: number('kcal_100g', 900), protein: protein, carbs: carbs, fat: fat),
  );
}
