import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../domain/models.dart';
import '../services/nutrition_coordinator.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/smart_image.dart';
import 'recipe_detail_screen.dart';

class ScanToMapScreen extends StatefulWidget {
  final NutritionCoordinator coordinator;
  const ScanToMapScreen({super.key, required this.coordinator});

  @override
  State<ScanToMapScreen> createState() => _ScanToMapScreenState();
}

class _ScanToMapScreenState extends State<ScanToMapScreen> {
  final _urlCtrl = TextEditingController();
  final _picker = ImagePicker();
  final _uuid = const Uuid();

  int _tabIdx = 1; // 0: Importer, 1: Catalogue, 2: Frigo
  List<Recipe> _catalog = [];
  List<FridgeBatch> _fridge = [];
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshData() async {
    final cats = await widget.coordinator.db.listRecipes();
    final fr = await widget.coordinator.db.listFridgeBatches();
    if (!mounted) return;
    setState(() {
      _catalog = cats;
      _fridge = fr;
    });
  }

  Future<void> _openRecipe(Recipe rec) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeDetailScreen(
          coordinator: widget.coordinator,
          recipe: rec,
        ),
      ),
    );
    await _refreshData();
  }

  Future<void> _importUrl() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty || _importing) return;
    FocusScope.of(context).unfocus();
    setState(() => _importing = true);
    try {
      final rec = await widget.coordinator.importRecipe(url);
      _urlCtrl.clear();
      await _refreshData();
      if (mounted) {
        setState(() => _tabIdx = 1);
        await _openRecipe(rec);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur import : $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _createCustomRecipe() async {
    final titleCtrl = TextEditingController();
    final servingsCtrl = TextEditingController(text: '2');
    String photoPath = '';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: const Text('Nouvelle recette'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final picked = await _picker.pickImage(
                    source: ImageSource.camera,
                    maxWidth: 1400,
                    imageQuality: 85,
                  );
                  if (picked == null) return;
                  final dir = await getApplicationDocumentsDirectory();
                  final dest = p.join(
                    dir.path,
                    'recipe_${DateTime.now().millisecondsSinceEpoch}.jpg',
                  );
                  await File(picked.path).copy(dest);
                  setModal(() => photoPath = dest);
                },
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: photoPath.isEmpty
                      ? Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(CupertinoIcons.camera, size: 28),
                              SizedBox(height: 6),
                              Text('Prendre une photo (optionnel)', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        )
                      : SmartImage(
                          pathOrUrl: photoPath,
                          width: double.infinity,
                          height: double.infinity,
                          borderRadius: 14,
                        ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Nom (ex: Routine du matin)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: servingsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Nombre de parts de base'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                if (title.isEmpty) return;
                final servings = (double.tryParse(servingsCtrl.text) ?? 2).clamp(1.0, 20.0);
                final rec = Recipe(
                  id: _uuid.v4(),
                  title: title,
                  sourcePlatform: 'custom',
                  servings: servings,
                  imageUrl: photoPath,
                  ingredients: [],
                );
                await widget.coordinator.saveRecipe(rec);
                if (ctx.mounted) Navigator.pop(ctx);
                await _refreshData();
                if (mounted) {
                  setState(() => _tabIdx = 1);
                  await _openRecipe(rec);
                }
              },
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _eatFromFridge(FridgeBatch batch) async {
    final plateCtrl = TextEditingController(text: '250');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(batch.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Total cuit estimé : ${batch.totalCookedWeightGrams.toInt()} g'),
            const SizedBox(height: 10),
            TextField(
              controller: plateCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: "Grammes mangés dans l'assiette",
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () async {
              final w = double.tryParse(plateCtrl.text) ?? 0;
              if (w > 0) {
                await widget.coordinator.logFromFridgeBatch(batch, w);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              if (!mounted) return;
              await _askIfFinished(batch);
            },
            child: const Text('Logger'),
          ),
        ],
      ),
    );
  }

  Future<void> _askIfFinished(FridgeBatch batch) async {
    final finished = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Plat terminé ?'),
        content: const Text(
          "Voulez-vous retirer ce plat du frigo ? (À faire manuellement si d'autres personnes en mangent encore.)",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Non, garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Oui, supprimer'),
          ),
        ],
      ),
    );
    if (finished == true) {
      await widget.coordinator.db.deleteFridgeBatch(batch.id);
      await _refreshData();
    }
  }

  Widget _buildImportTab() {
    final accent = LiquidGlassColors.accent(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, kLiquidGlassScrollBottomPadding),
        children: [
          LiquidGlassContainer(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(CupertinoIcons.link, size: 18, color: accent),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Importer depuis un lien',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Colle une URL Marmiton, Jow ou toute page compatible schema.org/Recipe.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: LiquidGlassColors.secondaryText(context),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    hintText: 'https://www.marmiton.org/...',
                    labelText: 'URL de la recette',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _importing ? null : _importUrl,
                  icon: _importing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(CupertinoIcons.arrow_down_circle, size: 19),
                  label: Text(_importing ? 'Importation...' : 'Importer la recette'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LiquidGlassContainer(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(CupertinoIcons.camera_fill, size: 20, color: accent),
              ),
              title: const Text(
                'Créer une recette maison',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Idéal pour tes plats persos ou ta « Routine du matin ».',
                style: TextStyle(color: LiquidGlassColors.secondaryText(context)),
              ),
              trailing: Icon(
                CupertinoIcons.chevron_right,
                size: 18,
                color: LiquidGlassColors.secondaryText(context),
              ),
              onTap: _createCustomRecipe,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogGalleryTab() {
    if (_catalog.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, kLiquidGlassScrollBottomPadding),
          child: LiquidGlassContainer(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.book,
                  size: 42,
                  color: LiquidGlassColors.secondaryText(context),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Aucune recette enregistrée',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => setState(() => _tabIdx = 0),
                  icon: const Icon(CupertinoIcons.arrow_down_circle, size: 18),
                  label: const Text('Importer ou créer'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshData,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, kLiquidGlassScrollBottomPadding),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemCount: _catalog.length,
        itemBuilder: (_, i) {
          final r = _catalog[i];
          return LiquidGlassContainer(
            borderRadius: 20,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _openRecipe(r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SmartImage(
                      pathOrUrl: r.imageUrl,
                      fallbackLabel: r.title,
                      isRecipe: true,
                      width: double.infinity,
                      height: double.infinity,
                      borderRadius: 0,
                      showBorder: false,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${r.servings.toInt()} parts · ${r.ingredients.length} ingr.${r.prepCount > 0 ? " · ${r.prepCount}x" : ""}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: LiquidGlassColors.secondaryText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFridgeTab() {
    if (_fridge.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, kLiquidGlassScrollBottomPadding),
          child: LiquidGlassContainer(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.snow,
                  size: 40,
                  color: LiquidGlassColors.secondaryText(context),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Aucun plat au frigo',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Valide une préparation depuis le Catalogue.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: LiquidGlassColors.secondaryText(context)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, kLiquidGlassScrollBottomPadding),
        itemCount: _fridge.length,
        itemBuilder: (_, i) {
          final b = _fridge[i];
          return LiquidGlassContainer(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: ListTile(
              leading: SmartImage(
                pathOrUrl: b.imageUrl,
                fallbackLabel: b.title,
                isRecipe: true,
                width: 48,
                height: 48,
                borderRadius: 12,
              ),
              title: Text(b.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Base cuite : ${b.totalCookedWeightGrams.toInt()} g',
                style: TextStyle(color: LiquidGlassColors.secondaryText(context)),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () => _eatFromFridge(b),
                    child: const Text('Manger'),
                  ),
                  IconButton(
                    icon: Icon(
                      CupertinoIcons.checkmark_circle,
                      color: LiquidGlassColors.secondaryText(context),
                    ),
                    tooltip: 'Plat terminé',
                    onPressed: () => _askIfFinished(b),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Recettes & Frigo'),
        actions: [
          LiquidGlassIconButton(
            icon: CupertinoIcons.plus,
            tooltip: 'Créer une recette',
            onPressed: _createCustomRecipe,
          ),
          const SizedBox(width: 14),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: LiquidGlassSegmentedControl(
              selectedIndex: _tabIdx,
              labels: [
                'Importer',
                'Catalogue (${_catalog.length})',
                'Frigo (${_fridge.length})',
              ],
              icons: const [
                CupertinoIcons.arrow_down_circle,
                CupertinoIcons.square_grid_2x2,
                CupertinoIcons.snow,
              ],
              onChanged: (i) => setState(() => _tabIdx = i),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tabIdx,
              children: [
                _buildImportTab(),
                _buildCatalogGalleryTab(),
                _buildFridgeTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
