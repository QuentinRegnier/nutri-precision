import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../domain/models.dart';

class LocalDatabase {
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getApplicationSupportDirectory();
    final dbPath = p.join(dir.path, 'nutri_precision.db');
    _db = await openDatabase(
      dbPath,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    await _seedCiqualIfNeeded(_db!);
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE products (
        id TEXT PRIMARY KEY,
        ean TEXT UNIQUE,
        name TEXT NOT NULL,
        brand TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL,
        image_url TEXT NOT NULL DEFAULT '',
        kcal REAL NOT NULL,
        proteins REAL NOT NULL,
        carbs REAL NOT NULL,
        sugars REAL NOT NULL DEFAULT 0,
        fats REAL NOT NULL,
        saturated_fats REAL NOT NULL DEFAULT 0,
        fibers REAL NOT NULL DEFAULT 0,
        salt REAL NOT NULL DEFAULT 0,
        default_yield_factor REAL NOT NULL DEFAULT 1.0
      );
    ''');

    await db.execute('''
      CREATE VIRTUAL TABLE products_fts USING fts5(
        id UNINDEXED, name, brand, tokenize='unicode61 remove_diacritics 2'
      );
    ''');

    await db.execute('''
      CREATE TABLE recipes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        source_url TEXT,
        source_platform TEXT NOT NULL DEFAULT 'custom',
        servings REAL NOT NULL DEFAULT 2,
        manual_cooked_weight_grams REAL,
        prep_count INTEGER NOT NULL DEFAULT 0,
        image_url TEXT NOT NULL DEFAULT ''
      );
    ''');

    await db.execute('''
      CREATE TABLE recipe_ingredients (
        id TEXT PRIMARY KEY,
        recipe_id TEXT NOT NULL,
        raw_label TEXT NOT NULL,
        product_id TEXT,
        raw_weight_grams REAL NOT NULL,
        yield_factor REAL NOT NULL DEFAULT 1.0,
        position INTEGER NOT NULL DEFAULT 0
      );
    ''');

    await db.execute('''
      CREATE TABLE ingredient_memory (
        norm_key TEXT PRIMARY KEY,
        product_id TEXT NOT NULL
      );
    ''');

    await db.execute('''
      CREATE TABLE fridge_batches (
        id TEXT PRIMARY KEY,
        recipe_id TEXT NOT NULL,
        title TEXT NOT NULL,
        image_url TEXT NOT NULL DEFAULT '',
        prepared_at TEXT NOT NULL,
        total_cooked_weight_grams REAL NOT NULL,
        total_raw_macros_json TEXT NOT NULL
      );
    ''');

    await db.execute('''
      CREATE TABLE consumption_logs (
        id TEXT PRIMARY KEY,
        consumed_at TEXT NOT NULL,
        label TEXT NOT NULL,
        product_id TEXT,
        recipe_id TEXT,
        consumed_weight_grams REAL NOT NULL,
        kcal REAL NOT NULL,
        proteins REAL NOT NULL,
        carbs REAL NOT NULL,
        sugars REAL NOT NULL,
        fats REAL NOT NULL,
        saturated_fats REAL NOT NULL,
        fibers REAL NOT NULL,
        salt REAL NOT NULL
      );
    ''');
    await db.execute('CREATE INDEX idx_logs_date ON consumption_logs(consumed_at DESC);');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE recipes ADD COLUMN prep_count INTEGER NOT NULL DEFAULT 0');
      await db.execute(
        'CREATE TABLE IF NOT EXISTS ingredient_memory (norm_key TEXT PRIMARY KEY, product_id TEXT NOT NULL)',
      );
      await db.execute('''
        CREATE TABLE IF NOT EXISTS fridge_batches (
          id TEXT PRIMARY KEY,
          recipe_id TEXT NOT NULL,
          title TEXT NOT NULL,
          prepared_at TEXT NOT NULL,
          total_cooked_weight_grams REAL NOT NULL,
          total_raw_macros_json TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute("ALTER TABLE recipes ADD COLUMN image_url TEXT NOT NULL DEFAULT ''");
      await db.execute("ALTER TABLE fridge_batches ADD COLUMN image_url TEXT NOT NULL DEFAULT ''");
    }
  }

  Future<void> _seedCiqualIfNeeded(Database db) async {
    final count = Sqflite.firstIntValue(
          await db.rawQuery("SELECT COUNT(*) FROM products WHERE source='ciqual'"),
        ) ??
        0;
    if (count > 0) return;
    final raw = await rootBundle.loadString('assets/ciqual_seed.json');
    final list = jsonDecode(raw) as List;
    final batch = db.batch();
    for (final item in list) {
      final prod = Product.fromMap(Map<String, dynamic>.from(item as Map));
      batch.insert('products', prod.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
      batch.insert('products_fts', {'id': prod.id, 'name': prod.name, 'brand': prod.brand});
    }
    await batch.commit(noResult: true);
  }

  String _normalizeKey(String label) =>
      label.toLowerCase().replaceAll(RegExp(r'[^a-zàâäéèêëîïôöùûüç0-9 ]'), ' ').trim();

  Future<void> saveIngredientMemory(String rawLabel, String productId) async {
    final key = _normalizeKey(rawLabel);
    if (key.isEmpty) return;
    final d = await db;
    await d.insert(
      'ingredient_memory',
      {'norm_key': key, 'product_id': productId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Product?> findRememberedProduct(String rawLabel) async {
    final key = _normalizeKey(rawLabel);
    if (key.isEmpty) return null;
    final d = await db;
    final rows = await d.query(
      'ingredient_memory',
      where: 'norm_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return getProductById(rows.first['product_id'] as String);
  }

  Future<Product?> getProductByEAN(String ean) async {
    final d = await db;
    final rows = await d.query('products', where: 'ean = ?', whereArgs: [ean], limit: 1);
    return rows.isEmpty ? null : Product.fromMap(rows.first);
  }

  Future<Product?> getProductById(String id) async {
    final d = await db;
    final rows = await d.query('products', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Product.fromMap(rows.first);
  }

  Future<void> upsertProduct(Product p) async {
    final d = await db;
    await d.insert('products', p.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    await d.delete('products_fts', where: 'id = ?', whereArgs: [p.id]);
    await d.insert('products_fts', {'id': p.id, 'name': p.name, 'brand': p.brand});
  }

  Future<List<Product>> searchProductsFTS(String query, {int limit = 25}) async {
    final clean = query.trim().replaceAll('"', '');
    if (clean.length < 2) return [];
    final d = await db;
    final ftsQuery = clean.split(RegExp(r'\s+')).map((w) => '"$w"*').join(' ');
    final rows = await d.rawQuery('''
      SELECT p.* FROM products p JOIN products_fts f ON f.id = p.id
      WHERE products_fts MATCH ?
      ORDER BY CASE p.source WHEN 'manual' THEN 0 WHEN 'off' THEN 1 ELSE 2 END, bm25(products_fts)
      LIMIT ?
    ''', [ftsQuery, limit]);
    return rows.map(Product.fromMap).toList();
  }

  Future<List<Product>> listNonCiqualProducts() async {
    final d = await db;
    final rows = await d.query('products', where: "source != 'ciqual'");
    return rows.map(Product.fromMap).toList();
  }

  /// Recherche unifiée interconnectée : Recettes + Mes produits (perso/OFF) + Ciqual.
  /// [filter] : 'all' | 'recipes' | 'mine' | 'ciqual'
  Future<List<FoodSearchItem>> searchUnified(
    String query, {
    String filter = 'all',
    bool includeRecipes = true,
    int limit = 30,
  }) async {
    final q = query.trim().toLowerCase();
    final results = <FoodSearchItem>[];

    if (includeRecipes && (filter == 'all' || filter == 'recipes')) {
      final recipes = await listRecipes();
      final matched = q.isEmpty
          ? recipes
          : recipes.where((r) => r.title.toLowerCase().contains(q)).toList();
      results.addAll(matched.map(FoodSearchItem.fromRecipe));
    }

    if (filter == 'all' || filter == 'mine' || filter == 'ciqual') {
      if (q.length < 2) {
        if (filter == 'all' || filter == 'mine') {
          final mine = await listNonCiqualProducts();
          results.addAll(mine.map(FoodSearchItem.fromProduct));
        }
      } else {
        final found = await searchProductsFTS(q, limit: limit);
        for (final p in found) {
          if (filter == 'mine' && p.source == 'ciqual') continue;
          if (filter == 'ciqual' && p.source != 'ciqual') continue;
          results.add(FoodSearchItem.fromProduct(p));
        }
      }
    }

    return results;
  }

  Future<void> saveRecipe(Recipe r) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.insert(
        'recipes',
        {
          'id': r.id,
          'title': r.title,
          'source_url': r.sourceUrl,
          'source_platform': r.sourcePlatform,
          'servings': r.servings,
          'manual_cooked_weight_grams': r.manualCookedWeightGrams,
          'prep_count': r.prepCount,
          'image_url': r.imageUrl,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.delete('recipe_ingredients', where: 'recipe_id = ?', whereArgs: [r.id]);
      for (int i = 0; i < r.ingredients.length; i++) {
        final ing = r.ingredients[i];
        await txn.insert('recipe_ingredients', {
          'id': ing.id,
          'recipe_id': r.id,
          'raw_label': ing.rawLabel,
          'product_id': ing.productId,
          'raw_weight_grams': ing.rawWeightGrams,
          'yield_factor': ing.yieldFactor,
          'position': i,
        });
      }
    });
  }

  Future<List<Recipe>> listRecipes() async {
    final d = await db;
    final rows = await d.query('recipes', orderBy: 'prep_count DESC');
    final result = <Recipe>[];
    for (final row in rows) {
      final recId = row['id'] as String;
      final ingRows = await d.query(
        'recipe_ingredients',
        where: 'recipe_id = ?',
        whereArgs: [recId],
        orderBy: 'position ASC',
      );
      final ings = <RecipeIngredient>[];
      for (final ir in ingRows) {
        final ing = RecipeIngredient.fromJson(ir);
        if (ing.productId != null) ing.product = await getProductById(ing.productId!);
        ings.add(ing);
      }
      result.add(Recipe(
        id: recId,
        title: row['title'] as String,
        sourceUrl: row['source_url'] as String?,
        sourcePlatform: (row['source_platform'] ?? 'custom') as String,
        servings: ((row['servings'] ?? 2) as num).toDouble(),
        manualCookedWeightGrams: row['manual_cooked_weight_grams'] != null
            ? ((row['manual_cooked_weight_grams']) as num).toDouble()
            : null,
        prepCount: ((row['prep_count'] ?? 0) as num).toInt(),
        imageUrl: (row['image_url'] ?? '') as String,
        ingredients: ings,
      ));
    }
    return result;
  }

  Future<Recipe?> getRecipeById(String id) async {
    final all = await listRecipes();
    for (final r in all) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<void> deleteRecipe(String id) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('recipe_ingredients', where: 'recipe_id = ?', whereArgs: [id]);
      await txn.delete('recipes', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> saveFridgeBatch(FridgeBatch b) async {
    final d = await db;
    await d.insert(
      'fridge_batches',
      {
        'id': b.id,
        'recipe_id': b.recipeId,
        'title': b.title,
        'image_url': b.imageUrl,
        'prepared_at': b.preparedAt.toUtc().toIso8601String(),
        'total_cooked_weight_grams': b.totalCookedWeightGrams,
        'total_raw_macros_json': jsonEncode(b.totalRawMacros.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<FridgeBatch>> listFridgeBatches() async {
    final d = await db;
    final rows = await d.query('fridge_batches', orderBy: 'prepared_at DESC');
    return rows
        .map((r) => FridgeBatch(
              id: r['id'] as String,
              recipeId: r['recipe_id'] as String,
              title: r['title'] as String,
              imageUrl: (r['image_url'] ?? '') as String,
              preparedAt: DateTime.parse(r['prepared_at'] as String).toLocal(),
              totalCookedWeightGrams: ((r['total_cooked_weight_grams']) as num).toDouble(),
              totalRawMacros: Macros.fromJson(
                Map<String, dynamic>.from(jsonDecode(r['total_raw_macros_json'] as String) as Map),
              ),
            ))
        .toList();
  }

  Future<void> deleteFridgeBatch(String id) async {
    final d = await db;
    await d.delete('fridge_batches', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> insertLog(ConsumptionLog log) async {
    final d = await db;
    await d.insert(
      'consumption_logs',
      {
        'id': log.id,
        'consumed_at': log.consumedAt.toUtc().toIso8601String(),
        'label': log.label,
        'product_id': log.productId,
        'recipe_id': log.recipeId,
        'consumed_weight_grams': log.consumedWeightGrams,
        ...log.macros.toJson(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteLog(String id) async {
    final d = await db;
    await d.delete('consumption_logs', where: 'id = ?', whereArgs: [id]);
  }

  ConsumptionLog _logFromRow(Map<String, Object?> r) => ConsumptionLog(
        id: r['id'] as String,
        consumedAt: DateTime.parse(r['consumed_at'] as String).toLocal(),
        label: r['label'] as String,
        productId: r['product_id'] as String?,
        recipeId: r['recipe_id'] as String?,
        consumedWeightGrams: ((r['consumed_weight_grams']) as num).toDouble(),
        macros: Macros.fromJson(Map<String, dynamic>.from(r)),
        imageUrl: (r['resolved_image_url'] ?? '') as String,
      );

  Future<List<ConsumptionLog>> listLogs({int limit = 200}) async {
    final d = await db;
    final rows = await d.rawQuery('''
      SELECT l.*,
             COALESCE(NULLIF(r.image_url, ''), NULLIF(p.image_url, ''), '') AS resolved_image_url
      FROM consumption_logs l
      LEFT JOIN products p ON p.id = l.product_id
      LEFT JOIN recipes r ON r.id = l.recipe_id
      ORDER BY l.consumed_at DESC
      LIMIT ?
    ''', [limit]);
    return rows.map(_logFromRow).toList();
  }

  Future<List<ConsumptionLog>> listLogsInRange(DateTime start, DateTime end) async {
    final d = await db;
    final fromIso = DateTime(start.year, start.month, start.day).toUtc().toIso8601String();
    final toIso = DateTime(end.year, end.month, end.day, 23, 59, 59).toUtc().toIso8601String();
    final rows = await d.rawQuery('''
      SELECT l.*,
             COALESCE(NULLIF(r.image_url, ''), NULLIF(p.image_url, ''), '') AS resolved_image_url
      FROM consumption_logs l
      LEFT JOIN products p ON p.id = l.product_id
      LEFT JOIN recipes r ON r.id = l.recipe_id
      WHERE l.consumed_at >= ? AND l.consumed_at <= ?
      ORDER BY l.consumed_at ASC
    ''', [fromIso, toIso]);
    return rows.map(_logFromRow).toList();
  }

  Future<void> clearUserDataForRebuild() async {
    final d = await db;
    await d.delete('consumption_logs');
    await d.delete('fridge_batches');
    await d.delete('recipe_ingredients');
    await d.delete('recipes');
    await d.delete('ingredient_memory');
    await d.delete('products', where: "source != 'ciqual'");
    await d.rawDelete("DELETE FROM products_fts WHERE id NOT IN (SELECT id FROM products)");
  }

  Future<Macros> getRollingDailyAverage(int windowDays) async {
    final d = await db;
    final since = DateTime.now().toUtc().subtract(Duration(days: windowDays)).toIso8601String();
    final rows = await d.rawQuery('''
      WITH daily AS (
        SELECT substr(consumed_at, 1, 10) AS day,
               SUM(kcal) AS kcal, SUM(proteins) AS proteins, SUM(carbs) AS carbs,
               SUM(sugars) AS sugars, SUM(fats) AS fats, SUM(saturated_fats) AS saturated_fats,
               SUM(fibers) AS fibers, SUM(salt) AS salt
        FROM consumption_logs WHERE consumed_at >= ? GROUP BY day
      )
      SELECT COALESCE(AVG(kcal),0) AS kcal, COALESCE(AVG(proteins),0) AS proteins,
             COALESCE(AVG(carbs),0) AS carbs, COALESCE(AVG(sugars),0) AS sugars,
             COALESCE(AVG(fats),0) AS fats, COALESCE(AVG(saturated_fats),0) AS saturated_fats,
             COALESCE(AVG(fibers),0) AS fibers, COALESCE(AVG(salt),0) AS salt
      FROM daily
    ''', [since]);
    return rows.isEmpty ? const Macros() : Macros.fromJson(rows.first);
  }
}
