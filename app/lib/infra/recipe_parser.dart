import 'dart:convert';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

class ParsedIngredient {
  final String rawLabel;
  final double weightGrams;
  final String cleanName;
  const ParsedIngredient(this.rawLabel, this.weightGrams, this.cleanName);
}

class ParsedRecipe {
  final String title;
  final String platform;
  final double servings;
  final String imageUrl;
  final List<ParsedIngredient> ingredients;
  const ParsedRecipe(
    this.title,
    this.platform,
    this.servings,
    this.imageUrl,
    this.ingredients,
  );
}

class RecipeParser {
  static final _ingRegex = RegExp(
    r"^\s*(\d+(?:[.,]\d+)?)\s*(kg|g|gr|mg|l|cl|ml|c\.?\s*à\s*s\.?|cuillères?\s*à\s*soupe|c\.?\s*à\s*c\.?|cuillères?\s*à\s*café|gousses?|tranches?|tran\.?|tr\.?|pincées?)?\s*(?:de\s+|d'|du\s+|des\s+)?(.+)$",
    caseSensitive: false,
  );

  static final _numRegex = RegExp(r'(\d+(?:[.,]\d+)?)');

  Future<ParsedRecipe> parseUrl(String rawUrl) async {
    final resp = await http.get(
      Uri.parse(rawUrl),
      headers: {'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)'},
    ).timeout(const Duration(seconds: 10));

    if (resp.statusCode != 200) {
      throw Exception('Erreur HTTP ${resp.statusCode}');
    }

    final doc = html_parser.parse(resp.body);
    final lowerUrl = rawUrl.toLowerCase();
    final platform = lowerUrl.contains('marmiton')
        ? 'marmiton'
        : (lowerUrl.contains('jow') ? 'jow' : 'custom');

    for (final script in doc.querySelectorAll('script[type*="ld+json"]')) {
      final rec = _tryParseJsonLd(script.text, platform);
      if (rec != null) return rec;
    }
    throw Exception('Aucune métadonnée schema.org/Recipe trouvée sur cette page.');
  }

  ParsedRecipe? _tryParseJsonLd(String rawJson, String platform) {
    dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      return null;
    }

    final candidates = <Map<String, dynamic>>[];
    if (decoded is Map<String, dynamic>) {
      if (decoded['@graph'] is List) {
        for (final item in decoded['@graph']) {
          if (item is Map<String, dynamic>) candidates.add(item);
        }
      } else {
        candidates.add(decoded);
      }
    } else if (decoded is List) {
      for (final item in decoded) {
        if (item is Map<String, dynamic>) candidates.add(item);
      }
    }

    for (final obj in candidates) {
      final type = obj['@type'];
      final isRecipe = (type is String && type.toLowerCase() == 'recipe') ||
          (type is List && type.any((t) => t.toString().toLowerCase() == 'recipe'));
      if (!isRecipe) continue;

      final title = (obj['name'] ?? '').toString().trim();
      final rawIngs = (obj['recipeIngredient'] as List? ?? []);
      if (title.isEmpty || rawIngs.isEmpty) continue;

      final servings = _parseServings(obj['recipeYield']);
      final imageUrl = _extractImageUrl(obj['image']);

      final ings = rawIngs
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .map(_parseLine)
          .toList();

      return ParsedRecipe(title, platform, servings, imageUrl, ings);
    }
    return null;
  }

  double _parseServings(dynamic rawYield) {
    if (rawYield is num && rawYield > 0) {
      return rawYield.toDouble();
    }
    if (rawYield is List && rawYield.isNotEmpty) {
      return _parseServings(rawYield.first);
    }
    if (rawYield is String) {
      final m = _numRegex.firstMatch(rawYield);
      if (m != null) {
        final v = double.tryParse(m.group(1)!.replaceAll(',', '.'));
        if (v != null && v > 0) return v;
      }
    }
    return 2.0;
  }

  String _extractImageUrl(dynamic rawImg) {
    if (rawImg is String) {
      return rawImg.trim();
    }
    if (rawImg is List && rawImg.isNotEmpty) {
      return _extractImageUrl(rawImg.first);
    }
    if (rawImg is Map && rawImg['url'] != null) {
      return rawImg['url'].toString().trim();
    }
    return '';
  }

  ParsedIngredient _parseLine(String line) {
    final m = _ingRegex.firstMatch(line);
    if (m == null) return ParsedIngredient(line, 100, line);

    final qty = double.tryParse(m.group(1)!.replaceAll(',', '.')) ?? 1.0;
    final unit = (m.group(2) ?? '').toLowerCase().trim();
    final name = (m.group(3) ?? line).trim();

    double grams;
    if (unit == 'kg' || unit == 'l') {
      grams = qty * 1000;
    } else if (unit == 'g' || unit == 'gr' || unit == 'ml') {
      grams = qty;
    } else if (unit == 'cl') {
      grams = qty * 10;
    } else if (unit == 'mg') {
      grams = qty / 1000;
    } else if (unit.contains('soupe') || unit.contains('à s')) {
      grams = qty * 15;
    } else if (unit.contains('café') || unit.contains('à c')) {
      grams = qty * 5;
    } else if (unit.startsWith('gousse')) {
      grams = qty * 5;
    } else if (unit.startsWith('tr')) {
      grams = qty * 25;
    } else if (unit.startsWith('pincée')) {
      grams = qty * 1;
    } else {
      final ln = name.toLowerCase();
      if (ln.contains('œuf') || ln.contains('oeuf')) {
        grams = qty * 55;
      } else if (ln.contains('oignon') || ln.contains('tomate') || ln.contains('pomme')) {
        grams = qty * 120;
      } else {
        grams = qty * 100;
      }
    }
    return ParsedIngredient(line, grams, name);
  }
}
