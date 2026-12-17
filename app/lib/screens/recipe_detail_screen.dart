import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../domain/models.dart';
import '../services/nutrition_coordinator.dart';
import '../services/recipe_log_helper.dart';
import '../widgets/smart_image.dart';
import '../widgets/unified_food_picker.dart';

class RecipeDetailScreen extends StatefulWidget {
  final NutritionCoordinator coordinator;
  final Recipe recipe;

  const RecipeDetailScreen({
    super.key,
    required this.coordinator,
    required this.recipe,
  });

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  final _picker = ImagePicker();
  final _uuid = const Uuid();

  late Recipe _recipe;
  late int _peopleCount;
  int _idx = 0;
  bool _cameraActive = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
    _peopleCount = _recipe.servings.round().clamp(1, 20);
  }

  Future<void> _saveCurrent({String? newImageUrl}) async {
    if (newImageUrl != null) {
      _recipe = Recipe(
        id: _recipe.id,
        title: _recipe.title,
        sourceUrl: _recipe.sourceUrl,
        sourcePlatform: _recipe.sourcePlatform,
        servings: _recipe.servings,
        manualCookedWeightGrams: _recipe.manualCookedWeightGrams,
        prepCount: _recipe.prepCount,
        imageUrl: newImageUrl,
        ingredients: _recipe.ingredients,
      );
    }
    await widget.coordinator.saveRecipe(_recipe);
    if (mounted) setState(() {});
  }

  Future<void> _changePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Prendre une photo du plat'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choisir depuis la photothèque'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await _picker.pickImage(source: source, maxWidth: 1400, imageQuality: 85);
    if (picked == null) return;

    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path, 'recipe_${_recipe.id}_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(picked.path).copy(dest);
    await _saveCurrent(newImageUrl: dest);
  }

  Future<void> _onBarcode(BarcodeCapture cap) async {
    if (!_cameraActive || _busy) return;
    final ean = cap.barcodes.firstOrNull?.rawValue;
    if (ean == null || ean.isEmpty) return;

    setState(() {
      _busy = true;
      _cameraActive = false;
    });

    try {
      final prod = await widget.coordinator.resolveByEAN(ean);
      if (prod != null && mounted && _idx < _recipe.ingredients.length) {
        final ing = _recipe.ingredients[_idx];
        ing.productId = prod.id;
        ing.product = prod;
        await _saveCurrent();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickProductForIngredient(RecipeIngredient ing) async {
    final chosen = await showUnifiedFoodPicker(
      context: context,
      coordinator: widget.coordinator,
      title: 'Associer : ${ing.rawLabel}',
      includeRecipes: false,
    );
    if (chosen?.product != null) {
      ing.productId = chosen!.product!.id;
      ing.product = chosen.product;
      await _saveCurrent();
    }
  }

  Future<void> _addIngredient() async {
    final chosen = await showUnifiedFoodPicker(
      context: context,
      coordinator: widget.coordinator,
      title: 'Ajouter un ingrédient',
      includeRecipes: false,
    );
    if (chosen?.product == null || !mounted) return;

    final p = chosen!.product!;
    final weightCtrl = TextEditingController(text: '100');
    final w = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.name),
        content: TextField(
          controller: weightCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Poids cru de base (g)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(weightCtrl.text.replaceAll(',', '.'))),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    if (w == null || w < 0) return;

    _recipe.ingredients.add(RecipeIngredient(
      id: _uuid.v4(),
      recipeId: _recipe.id,
      rawLabel: p.name,
      productId: p.id,
      product: p,
      rawWeightGrams: w,
      yieldFactor: p.defaultYieldFactor,
      position: _recipe.ingredients.length,
    ));
    await _saveCurrent();
  }

  Future<void> _editWeight(RecipeIngredient ing) async {
    final ctrl = TextEditingController(text: ing.rawWeightGrams.toStringAsFixed(0));
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Poids cru : ${ing.rawLabel}'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Grammes (base recette)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              _recipe.ingredients.removeWhere((e) => e.id == ing.id);
              if (_idx >= _recipe.ingredients.length && _idx > 0) _idx--;
              await _saveCurrent();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Supprimer', style: TextStyle(color: Colors.redAccent)),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () async {
              final w = double.tryParse(ctrl.text.replaceAll(',', '.'));
              if (w != null && w >= 0) {
                ing.rawWeightGrams = w;
                await _saveCurrent();
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  }

  Future<void> _logOnePortion() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await RecipeLogHelper.logServings(
        coordinator: widget.coordinator,
        recipe: _recipe,
        servingsEaten: 1,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('1 portion de "${_recipe.title}" ajoutée au Journal.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _prepareToFridge() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.coordinator.prepareRecipeIntoFridge(_recipe, _peopleCount);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Préparation ajoutée au Frigo pour $_peopleCount personne(s).')),
        );
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteRecipe() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer la recette ?'),
        content: Text('"${_recipe.title}" sera retirée du Catalogue.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.coordinator.db.deleteRecipe(_recipe.id);
      if (mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cameraActive && _recipe.ingredients.isNotEmpty) {
      final ing = _recipe.ingredients[_idx];
      return Scaffold(
        appBar: AppBar(
          title: Text('Scan ${_idx + 1}/${_recipe.ingredients.length}'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _cameraActive = false),
          ),
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Text('Cible : ${ing.rawLabel}', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            Expanded(child: MobileScanner(onDetect: _onBarcode)),
          ],
        ),
      );
    }

    final baseServings = _recipe.servings > 0 ? _recipe.servings : 1.0;
    final ratio = _peopleCount / baseServings;

    return Scaffold(
      appBar: AppBar(
        title: Text(_recipe.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Supprimer la recette',
            onPressed: _deleteRecipe,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Photo 4:3 (pas de recadrage excessif) + bouton édition photo
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: SmartImage(
                  pathOrUrl: _recipe.imageUrl,
                  fallbackLabel: _recipe.title,
                  isRecipe: true,
                  width: double.infinity,
                  height: double.infinity,
                  borderRadius: 16,
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: FilledButton.tonalIcon(
                  onPressed: _changePhoto,
                  icon: const Icon(Icons.photo_camera, size: 18),
                  label: Text(_recipe.imageUrl.isEmpty ? 'Ajouter photo' : 'Changer photo'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Portions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Préparer pour : $_peopleCount pers.',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Row(
                children: [
                  IconButton.outlined(
                    onPressed: () => setState(() => _peopleCount = (_peopleCount - 1).clamp(1, 20)),
                    icon: const Icon(Icons.remove),
                  ),
                  const SizedBox(width: 6),
                  IconButton.outlined(
                    onPressed: () => setState(() => _peopleCount = (_peopleCount + 1).clamp(1, 20)),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Barre de scan séquentiel (zéro troncature)
          if (_recipe.ingredients.isNotEmpty)
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${_idx + 1} / ${_recipe.ingredients.length}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _recipe.ingredients[_idx].rawLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        IconButton.outlined(
                          tooltip: 'Précédent',
                          onPressed: _idx > 0 ? () => setState(() => _idx--) : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => setState(() => _cameraActive = true),
                            icon: const Icon(Icons.qr_code_scanner, size: 18),
                            label: const Text('Scanner le produit'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          tooltip: 'Suivant',
                          onPressed: _idx + 1 < _recipe.ingredients.length ? () => setState(() => _idx++) : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 8),
          ..._recipe.ingredients.map((ing) {
            final prod = ing.product ?? ing.suggestedProduct;
            final scaledWeight = ing.rawWeightGrams * ratio;
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: ListTile(
                leading: SmartImage(
                  pathOrUrl: prod?.imageUrl ?? '',
                  fallbackLabel: prod?.name ?? ing.rawLabel,
                  width: 44,
                  height: 44,
                ),
                title: Text(ing.rawLabel),
                subtitle: Text(
                  prod != null ? '${prod.name} (${prod.brand.isEmpty ? prod.source : prod.brand})' : 'Non associé — toucher pour lier',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: TextButton(
                  onPressed: () => _editWeight(ing),
                  child: Text('${scaledWeight.toStringAsFixed(0)} g'),
                ),
                onTap: () => _pickProductForIngredient(ing),
              ),
            );
          }),

          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _addIngredient,
            icon: const Icon(Icons.add),
            label: const Text('Ajouter un ingrédient'),
          ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _logOnePortion,
            icon: const Icon(Icons.bolt),
            label: const Text('Logger 1 portion maintenant'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy ? null : _prepareToFridge,
            icon: const Icon(Icons.kitchen),
            label: const Text('Valider préparation → Mettre au Frigo'),
          ),
        ],
      ),
    );
  }
}
