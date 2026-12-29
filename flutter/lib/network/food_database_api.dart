import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/food.dart';
import 'open_food_facts_parser.dart';
import 'search_text.dart';

/// Why an online lookup failed; local data keeps working in every case.
sealed class FoodLookupException implements Exception {
  const FoodLookupException();
}

class NoConnection extends FoodLookupException {
  const NoConnection();
}

class RateLimited extends FoodLookupException {
  const RateLimited();
}

class ServerError extends FoodLookupException {
  const ServerError(this.code);

  final int code;
}

class BadResponse extends FoodLookupException {
  const BadResponse();
}

/// Online food database. Implementations throw [FoodLookupException].
abstract interface class FoodDatabaseApi {
  /// Full-text search; [romaniaOnly] restricts results to products sold in Romania.
  Future<List<RemoteProduct>> search(String text, {required bool romaniaOnly, required int limit});

  Future<RemoteProduct?> findByBarcode(String barcode);
}

/// Open Food Facts (https://openfoodfacts.org, data under ODbL, photos CC BY-SA).
/// Text search uses Search-a-licious, which is meant for search-as-you-type;
/// the legacy `cgi/search.pl` is not used. Limits: 10 search and 100 product
/// requests per minute, so callers debounce and cache. No account or key.
class OpenFoodFactsApi implements FoodDatabaseApi {
  static const _searchUrl = 'https://search.openfoodfacts.org/search';
  static const _productUrl = 'https://world.openfoodfacts.org/api/v2/product';
  static const _unitFields = 'nutrition_data_per,product_quantity_unit';
  static const _searchFields =
      'code,product_name,generic_name,brands,countries,image_small_url,nutriments,$_unitFields';
  static const _productFields =
      'code,product_name,generic_name,brands,countries_tags,image_front_small_url,nutriments,$_unitFields';
  static const _timeout = Duration(seconds: 10);

  /// Open Food Facts asks apps to identify themselves; no personal data is included.
  static const userAgent = 'Caloriq/0.1 (food diary)';

  @override
  Future<List<RemoteProduct>> search(String text, {required bool romaniaOnly, required int limit}) async {
    final tokens = SearchText.tokens(text);
    if (tokens.isEmpty) return const [];
    final query = tokens.join(' AND ') + (romaniaOnly ? ' AND countries:"en:romania"' : '');
    final url = '$_searchUrl?q=${Uri.encodeQueryComponent(query)}&page_size=$limit&langs=ro,en&fields=$_searchFields';
    return _parse(await _get(url), OpenFoodFactsParser.parseSearch);
  }

  @override
  Future<RemoteProduct?> findByBarcode(String barcode) async {
    if (!SearchText.isBarcode(barcode)) return null;
    final String body;
    try {
      body = await _get('$_productUrl/$barcode.json?fields=$_productFields');
    } on ServerError catch (e) {
      // The product endpoint answers 404 for a barcode it does not know.
      if (e.code == HttpStatus.notFound) return null;
      rethrow;
    }
    return _parse(body, OpenFoodFactsParser.parseProductResponse);
  }

  /// Malformed JSON and unexpected structure become [BadResponse].
  T _parse<T>(String body, T Function(String) parser) {
    try {
      return parser(body);
    } on FormatException {
      throw const BadResponse();
    } on TypeError {
      throw const BadResponse();
    }
  }

  Future<String> _get(String url) async {
    final client = HttpClient()
      ..connectionTimeout = _timeout
      ..userAgent = userAgent;
    try {
      final request = await client.getUrl(Uri.parse(url)).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode == HttpStatus.tooManyRequests) throw const RateLimited();
      if (response.statusCode != HttpStatus.ok) throw ServerError(response.statusCode);
      return await response.transform(utf8.decoder).join().timeout(_timeout);
    } on IOException {
      throw const NoConnection();
    } on TimeoutException {
      throw const NoConnection();
    } on FormatException {
      throw const BadResponse();
    } finally {
      client.close(force: true);
    }
  }
}
