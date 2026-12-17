import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../domain/models.dart';

class VaultStatus {
  final bool configured;
  final String folderName;
  const VaultStatus(this.configured, this.folderName);
}

/// Gère la persistance durable en JSON/JSONL dans un dossier iCloud Drive choisi par l'utilisateur.
class ICloudVaultStore {
  static const _channel = MethodChannel('com.nutriprecision/icloud_vault');

  Future<String?> pickVaultDirectory() async {
    try {
      return await _channel.invokeMethod<String>('pickVaultDirectory');
    } on PlatformException {
      return null;
    }
  }

  Future<VaultStatus> getStatus() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getVaultStatus');
      return VaultStatus((res?['configured'] ?? false) as bool, (res?['path'] ?? '') as String);
    } on PlatformException {
      return const VaultStatus(false, '');
    }
  }

  Future<void> appendConsumptionLog(ConsumptionLog log) async {
    final monthKey = DateFormat('yyyy-MM').format(log.consumedAt.toUtc());
    await _channel.invokeMethod('appendLine', {
      'relativePath': 'logs/$monthKey.jsonl',
      'line': jsonEncode(log.toJson()),
    });
  }

  Future<void> saveCustomProducts(List<Product> products) async {
    final encoded = jsonEncode(products.map((p) => p.toMap()).toList());
    await _channel.invokeMethod('writeAtomicFile', {
      'relativePath': 'products_custom.json',
      'content': encoded,
    });
  }

  Future<void> saveRecipe(Recipe recipe) async {
    await _channel.invokeMethod('writeAtomicFile', {
      'relativePath': 'recipes/${recipe.id}.json',
      'content': jsonEncode(recipe.toJson()),
    });
  }

  Future<List<Product>> readAllCustomProducts() async {
    final raw = await _channel.invokeMethod<String>('readFile', {'relativePath': 'products_custom.json'});
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List).map((e) => Product.fromMap(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<Recipe>> readAllRecipes() async {
    final map = await _channel.invokeMapMethod<String, String>('readAllFiles', {'relativeDir': 'recipes'});
    if (map == null) return [];
    final recipes = <Recipe>[];
    for (final content in map.values) {
      if (content.trim().isNotEmpty) {
        recipes.add(Recipe.fromJson(jsonDecode(content)));
      }
    }
    return recipes;
  }

  Future<List<ConsumptionLog>> readAllLogs() async {
    final map = await _channel.invokeMapMethod<String, String>('readAllFiles', {'relativeDir': 'logs'});
    if (map == null) return [];
    final logs = <ConsumptionLog>[];
    for (final content in map.values) {
      for (final line in const LineSplitter().convert(content)) {
        if (line.trim().isNotEmpty) {
          logs.add(ConsumptionLog.fromJson(jsonDecode(line)));
        }
      }
    }
    return logs;
  }
}
