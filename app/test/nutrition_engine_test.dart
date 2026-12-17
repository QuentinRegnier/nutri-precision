import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_precision/domain/models.dart';
import 'package:nutri_precision/engine/nutrition_engine.dart';

void main() {
  test('Conservation stricte de la masse et des nutriments', () {
    const pasta = Product(
      id: 'p1', name: 'Pâtes sèches', brand: 'Ciqual', source: 'ciqual',
      macrosPer100g: Macros(kcal: 350, proteins: 12, carbs: 70, fats: 1.5, fibers: 3),
    );
    const chicken = Product(
      id: 'p2', name: 'Blanc de poulet', brand: 'Ciqual', source: 'ciqual',
      macrosPer100g: Macros(kcal: 120, proteins: 23, carbs: 0, fats: 2.5),
    );
    const cheese = Product(
      id: 'p3', name: 'Emmental râpé', brand: 'Ciqual', source: 'ciqual',
      macrosPer100g: Macros(kcal: 380, proteins: 28, carbs: 0.5, fats: 29, salt: 0.7),
    );

    final recipe = Recipe(
      id: 'r1',
      title: 'Pâtes poulet fromage',
      ingredients: [
        RecipeIngredient(id: 'i1', recipeId: 'r1', rawLabel: '200g pâtes', product: pasta, rawWeightGrams: 200, yieldFactor: 2.3),
        RecipeIngredient(id: 'i2', recipeId: 'r1', rawLabel: '300g poulet', product: chicken, rawWeightGrams: 300, yieldFactor: 0.75),
        RecipeIngredient(id: 'i3', recipeId: 'r1', rawLabel: '100g emmental', product: cheese, rawWeightGrams: 100, yieldFactor: 1.0),
      ],
    );

    final p1 = NutritionEngine.calculateRecipePortion(recipe, 300);
    final p2 = NutritionEngine.calculateRecipePortion(recipe, 485);

    expect(p1.totalCookedWeightGrams, 785.0);
    expect((p1.macros.kcal + p2.macros.kcal - 1440.0).abs() < 0.05, true);
  });

  test('Priorité du poids cuit pesé manuellement', () {
    const rice = Product(
      id: 'r', name: 'Riz basmati', brand: 'Ciqual', source: 'ciqual',
      macrosPer100g: Macros(kcal: 350, proteins: 8, carbs: 78, fats: 0.5),
    );
    final recipe = Recipe(
      id: 'rec',
      title: 'Riz',
      manualCookedWeightGrams: 300,
      ingredients: [
        RecipeIngredient(id: 'i1', recipeId: 'rec', rawLabel: '100g riz', product: rice, rawWeightGrams: 100, yieldFactor: 2.8),
      ],
    );

    final res = NutritionEngine.calculateRecipePortion(recipe, 150);
    expect(res.totalCookedWeightGrams, 300.0);
    expect(res.macros.kcal, 175.0);
  });
}
