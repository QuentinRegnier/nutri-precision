import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../domain/models.dart';
import '../engine/nutrition_engine.dart';

class OpenFoodFactsClient {
  static const _userAgent = 'NutriPrecision/2.0 (local-first iOS personal tracker)';
  final _uuid = const Uuid();

  Future<Product?> fetchByEAN(String ean) async {
    final uri = Uri.parse('https://world.openfoodfacts.org/api/v2/product/$ean.json');
    final resp = await http.get(uri, headers: {'User-Agent': _userAgent}).timeout(const Duration(seconds: 8));
    if (resp.statusCode != 200) return null;

    final body = jsonDecode(resp.body) as Map<String, dynamic>;
    if (body['status'] != 1 || body['product'] == null) return null;

    final prod = body['product'] as Map<String, dynamic>;
    final nutr = (prod['nutriments'] ?? {}) as Map<String, dynamic>;

    double n(String key) => (nutr[key] is num) ? (nutr[key] as num).toDouble() : 0.0;

    final prot = n('proteins_100g');
    final carbs = n('carbohydrates_100g');
    final fats = n('fat_100g');
    final fibers = n('fiber_100g');
    var kcal = n('energy-kcal_100g');
    if (kcal <= 0 && (prot > 0 || carbs > 0 || fats > 0)) {
      kcal = 4 * prot + 4 * carbs + 9 * fats + 2 * fibers;
    }

    final macros = Macros(
      kcal: kcal,
      proteins: prot,
      carbs: carbs,
      sugars: n('sugars_100g'),
      fats: fats,
      saturatedFats: n('saturated-fat_100g'),
      fibers: fibers,
      salt: n('salt_100g'),
    );

    // Validation Atwater disponible via NutritionEngine.validateAtwaterCoherence(macros)
    NutritionEngine.validateAtwaterCoherence(macros);

    final name = (prod['product_name_fr'] ?? prod['product_name'] ?? 'Produit $ean').toString().trim();
    return Product(
      id: _uuid.v4(),
      ean: ean,
      name: name.isEmpty ? 'Produit $ean' : name,
      brand: (prod['brands'] ?? '').toString(),
      source: 'off',
      imageUrl: (prod['image_front_small_url'] ?? '').toString(),
      macrosPer100g: macros,
      defaultYieldFactor: 1.0,
    );
  }
}
