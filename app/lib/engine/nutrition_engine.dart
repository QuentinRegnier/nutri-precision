import 'dart:math';
import '../domain/models.dart';

class RecipePortionResult {
  final Macros macros;
  final double totalCookedWeightGrams;
  const RecipePortionResult(this.macros, this.totalCookedWeightGrams);
}

class NutritionEngine {
  static const Map<String, double> defaultYieldFactors = {
    'pasta_dry': 2.3,
    'rice_white_dry': 2.8,
    'rice_brown_dry': 2.5,
    'grains_dry': 2.5,
    'legumes_dry': 2.4,
    'potato_boiled': 0.95,
    'potato_roasted': 0.75,
    'meat': 0.75,
    'fish': 0.80,
    'veggie_roasted': 0.80,
    'veggie_steamed': 0.90,
    'raw_or_unchanged': 1.0,
  };

  static Macros calculateProductPortion(Macros per100g, double weightGrams) {
    if (weightGrams <= 0) {
      throw ArgumentError('Le poids doit être strictement positif.');
    }
    return _round(_scale(per100g, weightGrams / 100.0));
  }

  static double computeTotalCookedWeight(Recipe recipe) {
    if (recipe.manualCookedWeightGrams != null) {
      if (recipe.manualCookedWeightGrams! <= 0) {
        throw ArgumentError('Le poids cuit manuel doit être strictement positif.');
      }
      return recipe.manualCookedWeightGrams!;
    }
    double total = 0;
    for (final ing in recipe.ingredients) {
      if (ing.rawWeightGrams < 0 || ing.yieldFactor <= 0) {
        throw ArgumentError('Poids cru ou coefficient de cuisson invalide.');
      }
      total += ing.rawWeightGrams * ing.yieldFactor;
    }
    if (total <= 0) {
      throw StateError('Le poids total cuit est nul.');
    }
    return total;
  }

  static RecipePortionResult calculateRecipePortion(Recipe recipe, double plateWeightGrams) {
    if (plateWeightGrams <= 0) {
      throw ArgumentError('Le poids de la portion doit être strictement positif.');
    }
    final totalCooked = computeTotalCookedWeight(recipe);

    Macros totalRaw = const Macros();
    for (final ing in recipe.ingredients) {
      if (ing.product == null) {
        throw StateError('Ingrédient non associé : ${ing.rawLabel}');
      }
      totalRaw = _add(totalRaw, _scale(ing.product!.macrosPer100g, ing.rawWeightGrams / 100.0));
    }

    final ratio = plateWeightGrams / totalCooked;
    return RecipePortionResult(_round(_scale(totalRaw, ratio)), totalCooked);
  }

  static bool validateAtwaterCoherence(Macros m) {
    final estimated = 4 * m.proteins + 4 * m.carbs + 9 * m.fats + 2 * m.fibers;
    final diff = (m.kcal - estimated).abs();
    return diff <= 25 || (estimated > 0 && (diff / estimated) <= 0.15);
  }

  static Macros _scale(Macros m, double f) => Macros(
        kcal: m.kcal * f,
        proteins: m.proteins * f,
        carbs: m.carbs * f,
        sugars: m.sugars * f,
        fats: m.fats * f,
        saturatedFats: m.saturatedFats * f,
        fibers: m.fibers * f,
        salt: m.salt * f,
      );

  static Macros _add(Macros a, Macros b) => Macros(
        kcal: a.kcal + b.kcal,
        proteins: a.proteins + b.proteins,
        carbs: a.carbs + b.carbs,
        sugars: a.sugars + b.sugars,
        fats: a.fats + b.fats,
        saturatedFats: a.saturatedFats + b.saturatedFats,
        fibers: a.fibers + b.fibers,
        salt: a.salt + b.salt,
      );

  static Macros _round(Macros m) {
    double r(double v) => (v * 100).roundToDouble() / 100;
    return Macros(
      kcal: r(m.kcal),
      proteins: r(m.proteins),
      carbs: r(m.carbs),
      sugars: r(m.sugars),
      fats: r(m.fats),
      saturatedFats: r(m.saturatedFats),
      fibers: r(m.fibers),
      salt: r(m.salt),
    );
  }
}
