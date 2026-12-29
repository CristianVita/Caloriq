import 'package:sqflite/sqflite.dart';

import '../domain/barcodes.dart';
import '../domain/food.dart';
import '../domain/nutrition.dart';
import '../network/food_database_api.dart';
import '../network/search_text.dart';
import 'database.dart';
import 'generic_food_catalog.dart';
import 'rows.dart';

/// Food library: foods saved locally (usable offline) plus lookups in the
/// online database. Online answers are cached in memory so repeated queries
/// and the product screen do not hit the network again.
class FoodCatalogRepository {
  FoodCatalogRepository(this._database, this._api, this._generic, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  static const _minQueryLength = 3;
  static const _pageSize = 25;
  static const _maxCachedQueries = 40;
  static const _maxCachedProducts = 300;
  static const _cacheTtl = Duration(minutes: 15);
  static const _rateLimitCooldown = Duration(seconds: 60);

  final CaloriqDatabase _database;
  final FoodDatabaseApi _api;
  final GenericFoodCatalog _generic;
  final DateTime Function() _now;
  final _searchCache = <String, (List<RemoteProduct>, DateTime)>{};
  final _productCache = <String, (RemoteProduct?, DateTime)>{};
  DateTime? _blockedUntil;

  /// Saved foods matching [query] (name, brand or barcode); all recent foods when blank.
  Future<List<Food>> searchLocal(String query, {int limit = 30}) async {
    final tokens = SearchText.tokens(query);
    final barcode = SearchText.isBarcode(query) ? query.trim() : null;
    // The set is small, so it is filtered in memory (diacritics-insensitive).
    final rows = await _database.db.query('foods', orderBy: 'COALESCE(last_used_at, updated_at) DESC');
    return rows
        .map(foodOf)
        .where((food) {
          if (tokens.isEmpty) return true;
          if (barcode != null && food.barcode == barcode) return true;
          final haystack = SearchText.normalize('${food.name} ${food.brand ?? ''}');
          return tokens.every(haystack.contains);
        })
        .take(limit)
        .toList();
  }

  Future<Food?> getFood(int id) async => _food(await _row(_database.db, 'id', id));

  /// Bundled basic foods; works offline.
  Future<List<GenericFood>> searchGeneric(String query) => _generic.search(query);

  Future<GenericFood?> getGeneric(String id) => _generic.get(id);

  Future<Food?> getFoodByExternalId(String externalId) async =>
      _food(await _row(_database.db, 'external_id', externalId));

  Future<Food?> getFoodByBarcode(String barcode) async => _food(await _findSaved(_database.db, barcode));

  Food? _food(Row? row) => row == null ? null : foodOf(row);

  Future<Row?> _row(DatabaseExecutor db, String column, Object value) async {
    final rows = await db.query('foods', where: '$column = ?', whereArgs: [value], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  /// UPC-A codes may be stored with or without the leading zero of their EAN-13 form.
  Future<Row?> _findSaved(DatabaseExecutor db, String barcode) async {
    for (final variant in Barcodes.variants(barcode)) {
      final row = await _row(db, 'barcode', variant);
      if (row != null) return row;
    }
    return null;
  }

  /// Online search. Products sold in Romania come first, then international
  /// ones. A barcode-like query looks the product up directly.
  ///
  /// Throws [FoodLookupException] when offline, rate limited or the service fails.
  Future<List<RemoteProduct>> searchOnline(String query) async {
    final trimmed = query.trim();
    if (SearchText.isBarcode(trimmed)) return [?await findOnline(trimmed)];
    final key = SearchText.normalize(trimmed);
    if (key.length < _minQueryLength) return const [];
    final cached = _cached(_searchCache, key);
    if (cached != null) return cached.$1;
    _checkNotBlocked();

    final results = await _guarded(() async {
      Future<(List<RemoteProduct>, FoodLookupException?)> attempt(bool romaniaOnly) async {
        try {
          return (await _api.search(key, romaniaOnly: romaniaOnly, limit: _pageSize), null);
        } on FoodLookupException catch (e) {
          return (const <RemoteProduct>[], e);
        }
      }

      final [romanian, world] = await Future.wait([attempt(true), attempt(false)]);
      // Fail only when both requests failed; one answer is still useful.
      if (romanian.$2 != null && world.$2 != null) throw romanian.$2!;
      final seen = <String>{};
      final distinct = [...romanian.$1, ...world.$1].where((p) => seen.add(p.barcode)).toList();
      // The relevance order is kept inside each group.
      return [...distinct.where((p) => p.sellsInRomania), ...distinct.where((p) => !p.sellsInRomania)];
    });
    _put(_searchCache, key, results, _maxCachedQueries);
    for (final product in results) {
      _put(_productCache, product.barcode, product, _maxCachedProducts);
    }
    return results;
  }

  /// One product by barcode: memory cache first, then the network.
  Future<RemoteProduct?> findOnline(String barcode) async {
    final cached = _cached(_productCache, barcode);
    if (cached != null) return cached.$1;
    _checkNotBlocked();
    final product = await _guarded(() => _api.findByBarcode(barcode));
    _put(_productCache, barcode, product, _maxCachedProducts);
    return product;
  }

  /// Saves the food the user is about to log and returns its id (the food's
  /// "last used" time is refreshed). A food is identified by [foodId], by
  /// the barcode of [product] or by the id of [basic], so it is never saved twice. If the
  /// name or values differ from the stored ones, the stored food is
  /// corrected (and flagged), so the correction is reused next time; logged
  /// history keeps its own snapshot.
  Future<int> saveFood({
    int? foodId,
    RemoteProduct? product,
    required String name,
    String? brand,
    required NutritionFacts per100,
    required MeasureUnit unit,
    double? density,
    GenericFood? basic,
  }) => _database.write((txn) => _saveFood(txn, foodId, product, name, brand, per100, unit, density, basic));

  Future<int> _saveFood(
    DatabaseExecutor db,
    int? foodId,
    RemoteProduct? product,
    String name,
    String? brand,
    NutritionFacts per100,
    MeasureUnit unit,
    double? density,
    GenericFood? basic,
  ) async {
    final now = _now().millisecondsSinceEpoch;
    var row = foodId == null ? null : await _row(db, 'id', foodId);
    if (row == null && product != null) row = await _findSaved(db, product.barcode);
    if (row == null && basic != null) row = await _row(db, 'external_id', basic.id);
    if (row != null) {
      final existing = foodOf(row);
      final oldUnit = existing.nutritionUnit;
      final oldDensity = existing.densityGPerMl;
      // Filling in a previously unknown unit or density is not a correction.
      final changed =
          existing.name != name ||
          existing.per100 != per100 ||
          (oldUnit != null && oldUnit != unit) ||
          (oldDensity != null && oldDensity != density);
      final touched = changed || oldUnit != unit || oldDensity != density;
      await db.update(
        'foods',
        {
          ...factsColumns(per100),
          'nutrition_unit': unit.dbName,
          'density_g_per_ml': density,
          'name': name,
          'is_corrected': existing.isCorrected || (changed && existing.source != FoodSource.manual) ? 1 : 0,
          'last_used_at': now,
          if (touched) 'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [existing.id],
      );
      return existing.id;
    }
    final common = <String, Object?>{
      ...factsColumns(per100),
      'name': name,
      'nutrition_unit': unit.dbName,
      'density_g_per_ml': density,
      'last_used_at': now,
      'created_at': now,
      'updated_at': now,
    };
    if (basic != null) {
      return db.insert('foods', {
        ...common,
        'source': FoodSource.usda.dbName,
        'external_id': basic.id,
        'is_corrected': per100 != basic.per100 ? 1 : 0,
      });
    }
    if (product == null) throw ArgumentError('A new saved food needs an online product');
    final corrected =
        name != product.name ||
        per100 != product.per100 ||
        (product.nutritionUnit != null && product.nutritionUnit != unit);
    return db.insert('foods', {
      ...common,
      'brand': brand,
      'source': FoodSource.openFoodFacts.dbName,
      'external_id': product.barcode,
      'barcode': product.barcode,
      'image_url': product.imageUrl,
      'is_corrected': corrected ? 1 : 0,
    });
  }

  /// Saves a food the user typed by hand for a scanned [barcode] and returns
  /// its id, so the next scan finds it. A food already holding the barcode is
  /// updated instead.
  Future<int> saveManualFood({
    required String barcode,
    required String name,
    required NutritionFacts per100,
    required MeasureUnit unit,
    double? density,
  }) => _database.write((txn) async {
    final row = await _findSaved(txn, barcode);
    if (row != null) {
      final existing = foodOf(row);
      return _saveFood(txn, existing.id, null, name, existing.brand, per100, unit, density, null);
    }
    final now = _now().millisecondsSinceEpoch;
    return txn.insert('foods', {
      ...factsColumns(per100),
      'name': name,
      'nutrition_unit': unit.dbName,
      'density_g_per_ml': density,
      'source': FoodSource.manual.dbName,
      'barcode': barcode,
      'last_used_at': now,
      'created_at': now,
      'updated_at': now,
    });
  });

  Future<T> _guarded<T>(Future<T> Function() block) async {
    try {
      return await block();
    } on RateLimited {
      _blockedUntil = _now().add(_rateLimitCooldown);
      rethrow;
    }
  }

  /// After a 429 no request is sent for a minute, so the service is not hammered.
  void _checkNotBlocked() {
    final until = _blockedUntil;
    if (until != null && _now().isBefore(until)) throw const RateLimited();
  }

  (V,)? _cached<V>(Map<String, (V, DateTime)> cache, String key) {
    final entry = cache.remove(key);
    if (entry == null || !_now().isBefore(entry.$2.add(_cacheTtl))) return null;
    cache[key] = entry; // most recently used goes last
    return (entry.$1,);
  }

  void _put<V>(Map<String, (V, DateTime)> cache, String key, V value, int max) {
    cache.remove(key);
    cache[key] = (value, _now());
    if (cache.length > max) cache.remove(cache.keys.first);
  }
}
