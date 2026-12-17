import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/models.dart';

class OffSearchClient {
  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) {
      return double.tryParse(v.trim().replaceAll(',', '.')) ?? 0.0;
    }
    return 0.0;
  }

  Future<List<Product>> search(String query, {int pageSize = 15}) async {
    final q = query.trim();
    if (q.length < 2) return [];

    final uri = Uri.https('world.openfoodfacts.org', '/cgi/search.pl', {
      'search_terms': q,
      'search_simple': '1',
      'action': 'process',
      'json': '1',
      'page_size': '$pageSize',
      'fields':
          'code,product_name,product_name_fr,brands,image_front_small_url,image_url,nutriments',
    });

    final resp = await http.get(
      uri,
      headers: {'User-Agent': 'NutriPrecision/2.0 (iOS local app)'},
    ).timeout(const Duration(seconds: 10));

    if (resp.statusCode != 200) return [];
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawProducts = (data['products'] as List? ?? []);

    final out = <Product>[];
    for (final raw in rawProducts) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      final code = (m['code'] ?? '').toString().trim();
      final name = ((m['product_name_fr'] ?? m['product_name']) ?? '').toString().trim();
      if (code.isEmpty || name.isEmpty) continue;

      final nutr = m['nutriments'] is Map
          ? Map<String, dynamic>.from(m['nutriments'] as Map)
          : <String, dynamic>{};

      final kcal = _num(nutr['energy-kcal_100g'] ?? nutr['energy-kcal']);
      final img = (m['image_front_small_url'] ?? m['image_url'] ?? '').toString().trim();

      out.add(Product(
        id: 'off-$code',
        ean: code,
        name: name,
        brand: (m['brands'] ?? '').toString().split(',').first.trim(),
        source: 'off',
        imageUrl: img,
        macrosPer100g: Macros(
          kcal: kcal,
          proteins: _num(nutr['proteins_100g']),
          carbs: _num(nutr['carbohydrates_100g']),
          sugars: _num(nutr['sugars_100g']),
          fats: _num(nutr['fat_100g']),
          saturatedFats: _num(nutr['saturated-fat_100g']),
          fibers: _num(nutr['fiber_100g']),
          salt: _num(nutr['salt_100g']),
        ),
      ));
    }
    return out;
  }
}
