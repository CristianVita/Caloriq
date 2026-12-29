import '../domain/food.dart';
import '../domain/nutrition.dart';
import '../network/search_text.dart';

/// Basic foods (meat, vegetables, dairy and so on) bundled with the app: a
/// hand-picked part of USDA FoodData Central "SR Legacy" (public domain), with
/// Romanian and English names. Read once, on first use.
class GenericFoodCatalog {
  GenericFoodCatalog(this._read);

  static const asset = 'assets/generic_foods.tsv';

  final Future<String> Function() _read;
  Future<List<GenericFood>>? _cache;

  Future<List<GenericFood>> _all() => _cache ??= _read().then(parse);

  Future<GenericFood?> get(String id) async => (await _all()).where((f) => f.id == id).firstOrNull;

  /// Foods having a word that starts with each query word, Romanian or English, ignoring diacritics.
  Future<List<GenericFood>> search(String query, {int limit = 20}) async {
    final tokens = SearchText.tokens(query);
    if (tokens.isEmpty || tokens.every((t) => t.length < 2)) return const [];
    final matches = (await _all()).where((food) {
      final words = SearchText.tokens('${food.nameRo} ${food.nameEn}');
      return tokens.every((token) => words.any((word) => word.startsWith(token)));
    }).toList();
    // Names that begin with what was typed come first; otherwise the file order is kept.
    bool leads(GenericFood food) => SearchText.normalize(food.nameRo).startsWith(tokens.first);
    return [...matches.where(leads), ...matches.where((f) => !leads(f))].take(limit).toList();
  }

  /// One food per line, tab-separated: USDA id, Romanian name, English name,
  /// then per 100 g kcal, protein, carbs, fat, fibre, saturated fat, sugars
  /// and salt (blank = unknown), and the USDA description.
  static List<GenericFood> parse(String text) => [
    for (final line in text.split('\n'))
      if (line.trim().isNotEmpty) _parseLine(line.replaceAll('\r', '').split('\t')),
  ];

  static GenericFood _parseLine(List<String> columns) {
    double? value(int index) => double.tryParse(columns[index]);
    return GenericFood(
      id: 'usda:${columns[0]}',
      nameRo: columns[1],
      nameEn: columns[2],
      per100: NutritionFacts(
        energyKcal: value(3),
        protein: value(4),
        carbs: value(5),
        fat: value(6),
        fiber: value(7),
        saturatedFat: value(8),
        sugars: value(9),
        salt: value(10),
      ),
    );
  }
}
