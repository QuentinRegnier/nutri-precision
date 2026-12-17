import 'package:uuid/uuid.dart';
import '../data/icloud_vault_store.dart';
import '../data/local_db.dart';
import '../domain/models.dart';
import '../engine/nutrition_engine.dart';
import '../infra/off_client.dart';
import '../infra/recipe_parser.dart';
import 'health_service.dart';

class NutritionCoordinator {
  final LocalDatabase db;
  final ICloudVaultStore vault;
  final OpenFoodFactsClient off;
  final RecipeParser parser;
  final HealthService health;
  final _uuid = const Uuid();

  NutritionCoordinator({
    required this.db,
    required this.vault,
    required this.off,
    required this.parser,
    required this.health,
  });

  Future<Product?> resolveByEAN(String ean) async {
    final local = await db.getProductByEAN(ean);
    if (local != null) return local;
    final fetched = await off.fetchByEAN(ean);
    if (fetched == null) return null;
    await saveProduct(fetched);
    return fetched;
  }

  Future<void> saveProduct(Product product) async {
    await db.upsertProduct(product);
    final status = await vault.getStatus();
    if (status.configured) {
      await vault.saveCustomProducts(await db.listNonCiqualProducts());
    }
  }

  Future<Recipe> importRecipe(String url) async {
    final parsed = await parser.parseUrl(url);
    final recipeId = _uuid.v4();
    final ings = <RecipeIngredient>[];

    for (int i = 0; i < parsed.ingredients.length; i++) {
      final pIng = parsed.ingredients[i];
      // Priorité à la mémoire des produits déjà scannés pour cet ingrédient
      Product? suggested = await db.findRememberedProduct(pIng.rawLabel);
      if (suggested == null) {
        final matches = await db.searchProductsFTS(pIng.cleanName, limit: 1);
        if (matches.isNotEmpty) suggested = matches.first;
      }
      ings.add(RecipeIngredient(
        id: _uuid.v4(),
        recipeId: recipeId,
        rawLabel: pIng.rawLabel,
        productId: suggested?.id,
        product: suggested,
        suggestedProduct: suggested,
        rawWeightGrams: pIng.weightGrams,
        yieldFactor: suggested?.defaultYieldFactor ?? 1.0,
        position: i,
      ));
    }

    final recipe = Recipe(
      id: recipeId,
      title: parsed.title,
      sourceUrl: url,
      sourcePlatform: parsed.platform,
      servings: parsed.servings,
      ingredients: ings,
      imageUrl: parsed.imageUrl,
    );
    await saveRecipe(recipe);
    return recipe;
  }

  Future<void> saveRecipe(Recipe recipe) async {
    for (final ing in recipe.ingredients) {
      if (ing.productId != null) {
        await db.saveIngredientMemory(ing.rawLabel, ing.productId!);
      }
    }
    await db.saveRecipe(recipe);
    final status = await vault.getStatus();
    if (status.configured) {
      await vault.saveRecipe(recipe);
    }
  }

  /// Prépare une recette pour `peopleCount` personnes (multiplie les grammages crus par peopleCount),
  /// incrémente le compteur de préparations et place le plat dans le Frigo.
  Future<FridgeBatch> prepareRecipeIntoFridge(Recipe recipe, int peopleCount) async {
    final mult = peopleCount < 1 ? 1 : peopleCount;
    double totalCooked = 0;
    Macros totalRaw = const Macros();

    final scaledIngredients = recipe.ingredients.map((ing) {
      final scaledWeight = ing.rawWeightGrams * mult;
      totalCooked += scaledWeight * ing.yieldFactor;
      if (ing.product != null) {
        totalRaw = totalRaw.add(ing.product!.macrosPer100g.scale(scaledWeight / 100.0));
      }
      return ing;
    }).toList();

    if (recipe.manualCookedWeightGrams != null && recipe.manualCookedWeightGrams! > 0) {
      totalCooked = recipe.manualCookedWeightGrams! * mult;
    }

    recipe.prepCount += 1;
    final updatedRecipe = Recipe(
      id: recipe.id,
      title: recipe.title,
      sourceUrl: recipe.sourceUrl,
      sourcePlatform: recipe.sourcePlatform,
      servings: peopleCount.toDouble(),
      manualCookedWeightGrams: recipe.manualCookedWeightGrams,
      prepCount: recipe.prepCount,
      ingredients: scaledIngredients,
      imageUrl: recipe.imageUrl,
    );
    await saveRecipe(updatedRecipe);

    final batch = FridgeBatch(
      id: _uuid.v4(),
      recipeId: recipe.id,
      title: '${recipe.title} ($mult pers.)',
      preparedAt: DateTime.now(),
      totalCookedWeightGrams: totalCooked,
      totalRawMacros: totalRaw,
      imageUrl: recipe.imageUrl,
    );
    await db.saveFridgeBatch(batch);
    return batch;
  }

  Future<ConsumptionLog> logFromFridgeBatch(FridgeBatch batch, double plateWeightGrams) async {
    final macros = batch.macrosForPlate(plateWeightGrams);
    final log = ConsumptionLog(
      id: _uuid.v4(),
      consumedAt: DateTime.now(),
      label: batch.title,
      recipeId: batch.recipeId,
      consumedWeightGrams: plateWeightGrams,
      macros: macros,
    );
    await _persistLog(log);
    return log;
  }

  Future<ConsumptionLog> logProduct(Product product, double weightGrams) async {
    final macros = NutritionEngine.calculateProductPortion(product.macrosPer100g, weightGrams);
    final log = ConsumptionLog(
      id: _uuid.v4(),
      consumedAt: DateTime.now(),
      label: product.name,
      productId: product.id,
      consumedWeightGrams: weightGrams,
      macros: macros,
    );
    await _persistLog(log);
    return log;
  }

  Future<void> deleteLog(String id) async {
    await db.deleteLog(id);
  }

  Future<void> _persistLog(ConsumptionLog log) async {
    await db.insertLog(log);
    final status = await vault.getStatus();
    if (status.configured) {
      await vault.appendConsumptionLog(log);
    }
    try {
      await health.pushConsumptionLog(log);
    } catch (_) {}
  }

    Future<int> rebuildFromICloudVault() async {
    await db.clearUserDataForRebuild();
    final products = await vault.readAllCustomProducts();
    for (final p in products) {
      await db.upsertProduct(p);
    }
    final recipes = await vault.readAllRecipes();
    for (final r in recipes) {
      await db.saveRecipe(r);
    }
    final logs = await vault.readAllLogs();
    for (final l in logs) {
      await db.insertLog(l);
    }
    return logs.length;
  }

}
