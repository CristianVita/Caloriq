import 'dart:io';

import 'package:caloriq/data/generic_food_catalog.dart';
import 'package:caloriq/domain/nutrition.dart';
import 'package:caloriq/network/open_food_facts_parser.dart';
import 'package:caloriq/network/search_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Basic foods (the list that ships with the app)', () {
    final text = File(GenericFoodCatalog.asset).readAsStringSync();
    final catalog = GenericFoodCatalog(() async => text);

    test('is the same list as in the Kotlin app', () {
      String lines(String s) => s.replaceAll('\r', '');
      expect(lines(text), lines(File('../app/src/main/assets/generic_foods.tsv').readAsStringSync()));
    });

    test('every line has plausible values and a unique id', () {
      final foods = GenericFoodCatalog.parse(text);
      expect(foods.length, greaterThan(150));
      expect(foods.map((f) => f.id).toSet(), hasLength(foods.length));
      for (final food in foods) {
        final f = food.per100;
        expect(f.energyKcal, inInclusiveRange(0, 902), reason: food.nameRo);
        expect(f.protein! + f.carbs! + f.fat!, lessThanOrEqualTo(100.5), reason: food.nameRo);
      }
    });

    test('searches both languages without diacritics', () async {
      expect((await catalog.search('ceafa porc')).first.nameRo, 'Ceafă de porc, la grătar');
      expect((await catalog.search('pork neck')).first.nameRo, 'Ceafă de porc, la grătar');
      expect(await catalog.search('muraturi'), isEmpty);
      expect((await catalog.search('murati')).any((f) => f.nameRo.startsWith('Castraveți murați')), isTrue);
      // "ou" is a word start in "Ou, fiert" but not inside "shoulder" or "sour".
      final eggs = (await catalog.search('ou')).map((f) => f.nameRo).toList();
      expect(eggs, contains('Albuș de ou'));
      expect(eggs.every((n) => n.startsWith('Ou') || n.endsWith(' ou')), isTrue, reason: '$eggs');
    });

    test('a blank query lists nothing', () async {
      expect(await catalog.search('  '), isEmpty);
    });
  });

  group('Open Food Facts parser', () {
    test('parses a search hit with all nutrients', () {
      final product = OpenFoodFactsParser.parseSearch(
        '{"hits":[{"code":"5941355000688","brands":["xx:zuzu","Other"],"countries":["en:romania"],'
        '"product_name":"Lapte integral 3,5%","image_small_url":"https://images.openfoodfacts.org/a.jpg",'
        '"nutriments":{"energy-kcal_100g":64,"proteins_100g":3.3,"carbohydrates_100g":4.8,"fat_100g":3.5,'
        '"fiber_100g":0,"saturated-fat_100g":2.3,"sugars_100g":4.8,"salt_100g":0.1}}],"count":1}',
      ).single;
      expect(product.barcode, '5941355000688');
      expect(product.name, 'Lapte integral 3,5%');
      expect(product.brand, 'zuzu');
      expect(product.sellsInRomania, isTrue);
      expect(product.imageUrl, 'https://images.openfoodfacts.org/a.jpg');
      expect(
        product.per100,
        const NutritionFacts(
          energyKcal: 64,
          protein: 3.3,
          carbs: 4.8,
          fat: 3.5,
          fiber: 0, // a real zero is kept
          saturatedFat: 2.3,
          sugars: 4.8,
          salt: 0.1,
        ),
      );
    });

    test('skips hits without a name or code', () {
      const body = '{"hits":[{"code":"1","product_name":" "},{"product_name":"x"},{"code":"2","product_name":"Ok"}]}';
      expect(OpenFoodFactsParser.parseSearch(body).map((p) => p.barcode), ['2']);
    });

    test('missing nutriments stay unknown', () {
      final product = OpenFoodFactsParser.parseSearch('{"hits":[{"code":"2","product_name":"Ok"}]}').single;
      expect(product.per100, NutritionFacts.unknown);
      expect(product.brand, isNull);
      expect(product.imageUrl, isNull);
      expect(product.sellsInRomania, isFalse);
    });

    test('converts kilojoules and sodium when the direct values are missing', () {
      final facts = OpenFoodFactsParser.parseSearch(
        '{"hits":[{"code":"3","product_name":"X","nutriments":{"energy-kj_100g":1046,"sodium_100g":0.4,"proteins_100g":"7.5"}}]}',
      ).single.per100;
      expect(facts.energyKcal, closeTo(250, 0.1));
      expect(facts.salt, closeTo(1, 0.0001));
      expect(facts.protein, 7.5); // numbers sent as strings are accepted
    });

    test('implausible values become unknown', () {
      final facts = OpenFoodFactsParser.parseSearch(
        '{"hits":[{"code":"4","product_name":"X","nutriments":'
        '{"energy-kcal_100g":5000,"fat_100g":250,"proteins_100g":-3,"carbohydrates_100g":12}}]}',
      ).single.per100;
      expect(facts, const NutritionFacts(carbs: 12));
    });

    test('only https images are accepted', () {
      const body = '{"hits":[{"code":"5","product_name":"X","image_small_url":"http://insecure/a.jpg"}]}';
      expect(OpenFoodFactsParser.parseSearch(body).single.imageUrl, isNull);
    });

    test('the reference unit is read only when the fields agree', () {
      MeasureUnit? unit(String fields) =>
          OpenFoodFactsParser.parseSearch('{"hits":[{"code":"9","product_name":"X"$fields}]}').single.nutritionUnit;
      expect(unit(',"nutrition_data_per":"100ml","product_quantity_unit":"ml"'), MeasureUnit.milliliter);
      expect(unit(',"product_quantity_unit":"ml"'), MeasureUnit.milliliter);
      expect(unit(',"nutrition_data_per":"100ml"'), MeasureUnit.milliliter);
      expect(unit(',"nutrition_data_per":"100g","product_quantity_unit":"g"'), MeasureUnit.gram);
      // "100g" is also the database default, so it proves nothing on its own.
      expect(unit(',"nutrition_data_per":"100g"'), isNull);
      expect(unit(',"nutrition_data_per":"100g","product_quantity_unit":"ml"'), isNull);
      expect(unit(',"nutrition_data_per":"100ml","product_quantity_unit":"g"'), isNull);
      expect(unit(''), isNull);
    });

    test('parses a product response and not found', () {
      final product = OpenFoodFactsParser.parseProductResponse(
        '{"code":"7","status":1,"product":{"code":"7","product_name":"Almette","brands":"Almette, Hochland",'
        '"countries_tags":["en:france","en:romania"],"image_front_small_url":"https://x/y.jpg",'
        '"nutriments":{"energy-kcal_100g":258}}}',
      )!;
      expect(product.brand, 'Almette');
      expect(product.sellsInRomania, isTrue);
      expect(product.per100.energyKcal, 258);
      expect(
        OpenFoodFactsParser.parseProductResponse('{"code":"8","status":0,"status_verbose":"product not found"}'),
        isNull,
      );
    });
  });

  group('Search text', () {
    test('removes Romanian diacritics and punctuation', () {
      expect(SearchText.normalize('  Brânză, de VACI! '), 'branza de vaci');
      expect(SearchText.normalize('șașță ţară ȘȚ'), 'sasta tara st');
      expect(SearchText.normalize('a"(b)'), 'a b');
      expect(SearchText.normalize('brânza\u0306'), 'branza'); // a combining mark
    });

    test('tokens split on whitespace', () {
      expect(SearchText.tokens('Lapte  Zuzu'), ['lapte', 'zuzu']);
      expect(SearchText.tokens('  !! '), isEmpty);
    });

    test('detects barcodes', () {
      expect(SearchText.isBarcode('5941355000688'), isTrue);
      expect(SearchText.isBarcode(' 01017241 '), isTrue);
      expect(SearchText.isBarcode('1234567'), isFalse);
      expect(SearchText.isBarcode('12345678901234567'), isFalse);
      expect(SearchText.isBarcode('lapte12345678'), isFalse);
    });
  });
}
