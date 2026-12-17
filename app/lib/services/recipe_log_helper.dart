import 'package:uuid/uuid.dart';
import '../domain/models.dart';
import 'nutrition_coordinator.dart';

class RecipeLogHelper {
  static double estimateCookedWeight(Recipe recipe) {
    if (recipe.manualCookedWeightGrams != null && recipe.manualCookedWeightGrams! > 0) {
      return recipe.manualCookedWeightGrams!;
    }
    double cooked = 0;
    for (final ing in recipe.ingredients) {
      final f = ing.yieldFactor > 0 ? ing.yieldFactor : 1.0;
      cooked += ing.rawWeightGrams * f;
    }
    return cooked > 0 ? cooked : 100.0;
  }

  static Macros computeTotalMacros(Recipe recipe) {
    Macros total = const Macros();
    for (final ing in recipe.ingredients) {
      final prod = ing.product;
      if (prod != null) {
        total = total.add(prod.macrosPer100g.scale(ing.rawWeightGrams / 100.0));
      }
    }
    return total;
  }

  static Future<void> logServings({
    required NutritionCoordinator coordinator,
    required Recipe recipe,
    required double servingsEaten,
  }) async {
    final baseServings = recipe.servings > 0 ? recipe.servings : 1.0;
    final cookedTotal = estimateCookedWeight(recipe);
    final plateWeight = (cookedTotal * (servingsEaten / baseServings)).clamp(1.0, 5000.0);

    final batch = FridgeBatch(
      id: 'instant-${const Uuid().v4()}',
      recipeId: recipe.id,
      title: recipe.title,
      imageUrl: recipe.imageUrl,
      preparedAt: DateTime.now(),
      totalCookedWeightGrams: cookedTotal,
      totalRawMacros: computeTotalMacros(recipe),
    );
    await coordinator.logFromFridgeBatch(batch, plateWeight);
  }
}
