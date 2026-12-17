class Macros {
  final double kcal;
  final double proteins;
  final double carbs;
  final double sugars;
  final double fats;
  final double saturatedFats;
  final double fibers;
  final double salt;

  const Macros({
    this.kcal = 0,
    this.proteins = 0,
    this.carbs = 0,
    this.sugars = 0,
    this.fats = 0,
    this.saturatedFats = 0,
    this.fibers = 0,
    this.salt = 0,
  });

  Macros scale(double factor) => Macros(
        kcal: kcal * factor,
        proteins: proteins * factor,
        carbs: carbs * factor,
        sugars: sugars * factor,
        fats: fats * factor,
        saturatedFats: saturatedFats * factor,
        fibers: fibers * factor,
        salt: salt * factor,
      );

  Macros add(Macros other) => Macros(
        kcal: kcal + other.kcal,
        proteins: proteins + other.proteins,
        carbs: carbs + other.carbs,
        sugars: sugars + other.sugars,
        fats: fats + other.fats,
        saturatedFats: saturatedFats + other.saturatedFats,
        fibers: fibers + other.fibers,
        salt: salt + other.salt,
      );

  Map<String, dynamic> toJson() => {
        'kcal': kcal,
        'proteins': proteins,
        'carbs': carbs,
        'sugars': sugars,
        'fats': fats,
        'saturated_fats': saturatedFats,
        'fibers': fibers,
        'salt': salt,
      };

  factory Macros.fromJson(Map<String, dynamic> j) => Macros(
        kcal: ((j['kcal'] ?? 0) as num).toDouble(),
        proteins: ((j['proteins'] ?? 0) as num).toDouble(),
        carbs: ((j['carbs'] ?? 0) as num).toDouble(),
        sugars: ((j['sugars'] ?? 0) as num).toDouble(),
        fats: ((j['fats'] ?? 0) as num).toDouble(),
        saturatedFats: ((j['saturated_fats'] ?? 0) as num).toDouble(),
        fibers: ((j['fibers'] ?? 0) as num).toDouble(),
        salt: ((j['salt'] ?? 0) as num).toDouble(),
      );
}

class Product {
  final String id;
  final String? ean;
  final String name;
  final String brand;
  final String source; // 'ciqual' | 'off' | 'manual'
  final String imageUrl;
  final Macros macrosPer100g;
  final double defaultYieldFactor;

  const Product({
    required this.id,
    this.ean,
    required this.name,
    required this.brand,
    required this.source,
    this.imageUrl = '',
    required this.macrosPer100g,
    this.defaultYieldFactor = 1.0,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'ean': ean,
        'name': name,
        'brand': brand,
        'source': source,
        'image_url': imageUrl,
        'kcal': macrosPer100g.kcal,
        'proteins': macrosPer100g.proteins,
        'carbs': macrosPer100g.carbs,
        'sugars': macrosPer100g.sugars,
        'fats': macrosPer100g.fats,
        'saturated_fats': macrosPer100g.saturatedFats,
        'fibers': macrosPer100g.fibers,
        'salt': macrosPer100g.salt,
        'default_yield_factor': defaultYieldFactor,
      };

  factory Product.fromMap(Map<String, dynamic> m) => Product(
        id: m['id'] as String,
        ean: m['ean'] as String?,
        name: m['name'] as String,
        brand: (m['brand'] ?? '') as String,
        source: (m['source'] ?? 'manual') as String,
        imageUrl: (m['image_url'] ?? '') as String,
        macrosPer100g: Macros.fromJson(m),
        defaultYieldFactor: ((m['default_yield_factor'] ?? 1.0) as num).toDouble(),
      );
}

class RecipeIngredient {
  final String id;
  final String recipeId;
  final String rawLabel;
  String? productId;
  Product? product;
  Product? suggestedProduct;
  double rawWeightGrams;
  double yieldFactor;
  int position;

  RecipeIngredient({
    required this.id,
    required this.recipeId,
    required this.rawLabel,
    this.productId,
    this.product,
    this.suggestedProduct,
    required this.rawWeightGrams,
    this.yieldFactor = 1.0,
    this.position = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'recipe_id': recipeId,
        'raw_label': rawLabel,
        'product_id': productId,
        'raw_weight_grams': rawWeightGrams,
        'yield_factor': yieldFactor,
        'position': position,
      };

  factory RecipeIngredient.fromJson(Map<String, dynamic> j) => RecipeIngredient(
        id: j['id'] as String,
        recipeId: j['recipe_id'] as String,
        rawLabel: j['raw_label'] as String,
        productId: j['product_id'] as String?,
        rawWeightGrams: ((j['raw_weight_grams'] ?? 0) as num).toDouble(),
        yieldFactor: ((j['yield_factor'] ?? 1.0) as num).toDouble(),
        position: ((j['position'] ?? 0) as num).toInt(),
      );
}

class Recipe {
  final String id;
  final String title;
  final String? sourceUrl;
  final String sourcePlatform;
  final double servings;
  double? manualCookedWeightGrams;
  int prepCount;
  final String imageUrl;
  final List<RecipeIngredient> ingredients;

  Recipe({
    required this.id,
    required this.title,
    this.sourceUrl,
    this.sourcePlatform = 'custom',
    this.servings = 2,
    this.manualCookedWeightGrams,
    this.prepCount = 0,
    this.imageUrl = '',
    required this.ingredients,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'source_url': sourceUrl,
        'source_platform': sourcePlatform,
        'servings': servings,
        'manual_cooked_weight_grams': manualCookedWeightGrams,
        'prep_count': prepCount,
        'image_url': imageUrl,
        'ingredients': ingredients.map((e) => e.toJson()).toList(),
      };

  factory Recipe.fromJson(Map<String, dynamic> j) => Recipe(
        id: j['id'] as String,
        title: j['title'] as String,
        sourceUrl: j['source_url'] as String?,
        sourcePlatform: (j['source_platform'] ?? 'custom') as String,
        servings: ((j['servings'] ?? 2) as num).toDouble(),
        manualCookedWeightGrams: j['manual_cooked_weight_grams'] != null
            ? ((j['manual_cooked_weight_grams']) as num).toDouble()
            : null,
        prepCount: ((j['prep_count'] ?? 0) as num).toInt(),
        imageUrl: (j['image_url'] ?? '') as String,
        ingredients: (j['ingredients'] as List? ?? [])
            .map((e) => RecipeIngredient.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

/// Plat préparé conservé au frigo jusqu'à suppression manuelle ("Plat terminé ?").
class FridgeBatch {
  final String id;
  final String recipeId;
  final String title;
  final String imageUrl;
  final DateTime preparedAt;
  final double totalCookedWeightGrams;
  final Macros totalRawMacros;

  const FridgeBatch({
    required this.id,
    required this.recipeId,
    required this.title,
    this.imageUrl = '',
    required this.preparedAt,
    required this.totalCookedWeightGrams,
    required this.totalRawMacros,
  });

  Macros macrosForPlate(double plateWeightGrams) {
    final ratio = plateWeightGrams / totalCookedWeightGrams;
    final scaled = totalRawMacros.scale(ratio);
    double r(double v) => (v * 100).roundToDouble() / 100;
    return Macros(
      kcal: r(scaled.kcal),
      proteins: r(scaled.proteins),
      carbs: r(scaled.carbs),
      sugars: r(scaled.sugars),
      fats: r(scaled.fats),
      saturatedFats: r(scaled.saturatedFats),
      fibers: r(scaled.fibers),
      salt: r(scaled.salt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'recipe_id': recipeId,
        'title': title,
        'image_url': imageUrl,
        'prepared_at': preparedAt.toUtc().toIso8601String(),
        'total_cooked_weight_grams': totalCookedWeightGrams,
        'total_raw_macros': totalRawMacros.toJson(),
      };

  factory FridgeBatch.fromJson(Map<String, dynamic> j) => FridgeBatch(
        id: j['id'] as String,
        recipeId: j['recipe_id'] as String,
        title: j['title'] as String,
        imageUrl: (j['image_url'] ?? '') as String,
        preparedAt: DateTime.parse(j['prepared_at'] as String).toLocal(),
        totalCookedWeightGrams: ((j['total_cooked_weight_grams'] ?? 0) as num).toDouble(),
        totalRawMacros: Macros.fromJson(Map<String, dynamic>.from(j['total_raw_macros'] as Map)),
      );
}

class ConsumptionLog {
  final String id;
  final DateTime consumedAt;
  final String label;
  final String? productId;
  final String? recipeId;
  final double consumedWeightGrams;
  final Macros macros;
  final String imageUrl;

  const ConsumptionLog({
    required this.id,
    required this.consumedAt,
    required this.label,
    this.productId,
    this.recipeId,
    required this.consumedWeightGrams,
    required this.macros,
    this.imageUrl = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'consumed_at': consumedAt.toUtc().toIso8601String(),
        'label': label,
        'product_id': productId,
        'recipe_id': recipeId,
        'consumed_weight_grams': consumedWeightGrams,
        'macros': macros.toJson(),
      };

  factory ConsumptionLog.fromJson(Map<String, dynamic> j) => ConsumptionLog(
        id: j['id'] as String,
        consumedAt: DateTime.parse(j['consumed_at'] as String).toLocal(),
        label: j['label'] as String,
        productId: j['product_id'] as String?,
        recipeId: j['recipe_id'] as String?,
        consumedWeightGrams: ((j['consumed_weight_grams']) as num).toDouble(),
        macros: Macros.fromJson(Map<String, dynamic>.from(j['macros'] as Map)),
      );
}

enum FoodSearchItemKind { recipe, product }

class FoodSearchItem {
  final FoodSearchItemKind kind;
  final Product? product;
  final Recipe? recipe;

  const FoodSearchItem._({required this.kind, this.product, this.recipe});

  factory FoodSearchItem.fromProduct(Product p) =>
      FoodSearchItem._(kind: FoodSearchItemKind.product, product: p);

  factory FoodSearchItem.fromRecipe(Recipe r) =>
      FoodSearchItem._(kind: FoodSearchItemKind.recipe, recipe: r);

  bool get isRecipe => kind == FoodSearchItemKind.recipe;
  String get id => isRecipe ? recipe!.id : product!.id;
  String get title => isRecipe ? recipe!.title : product!.name;
  String get imageUrl => isRecipe ? recipe!.imageUrl : product!.imageUrl;
  String get sourceTag => isRecipe
      ? 'Recette'
      : (product!.source == 'ciqual'
          ? 'Ciqual'
          : (product!.source == 'off' ? 'Scanné (OFF)' : 'Perso'));
}
