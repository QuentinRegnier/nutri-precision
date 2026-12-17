import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../domain/models.dart';
import '../infra/off_search_client.dart';
import '../services/nutrition_coordinator.dart';
import 'smart_image.dart';

Future<FoodSearchItem?> showUnifiedFoodPicker({
  required BuildContext context,
  required NutritionCoordinator coordinator,
  String title = 'Choisir un aliment ou une recette',
  bool includeRecipes = true,
}) {
  return showModalBottomSheet<FoodSearchItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _UnifiedFoodPickerSheet(
      coordinator: coordinator,
      title: title,
      includeRecipes: includeRecipes,
    ),
  );
}

class _UnifiedFoodPickerSheet extends StatefulWidget {
  final NutritionCoordinator coordinator;
  final String title;
  final bool includeRecipes;

  const _UnifiedFoodPickerSheet({
    required this.coordinator,
    required this.title,
    required this.includeRecipes,
  });

  @override
  State<_UnifiedFoodPickerSheet> createState() => _UnifiedFoodPickerSheetState();
}

class _UnifiedFoodPickerSheetState extends State<_UnifiedFoodPickerSheet> {
  final _searchCtrl = TextEditingController();
  final _offClient = OffSearchClient();

  String _filter = 'all';
  bool _loading = false;
  bool _loadingOff = false;
  List<FoodSearchItem> _items = [];
  List<Product> _offResults = [];

  @override
  void initState() {
    super.initState();
    _runLocalSearch();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runLocalSearch() async {
    setState(() => _loading = true);
    try {
      final res = await widget.coordinator.db.searchUnified(
        _searchCtrl.text,
        filter: _filter,
        includeRecipes: widget.includeRecipes,
      );
      if (mounted) {
        setState(() {
          _items = res;
          _offResults = [];
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _searchOnlineOff() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) return;
    FocusScope.of(context).unfocus();
    setState(() => _loadingOff = true);
    try {
      final found = await _offClient.search(q);
      if (mounted) setState(() => _offResults = found);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Recherche en ligne indisponible : $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOff = false);
    }
  }

  Future<void> _scanBarcode() async {
    bool done = false;
    final prod = await Navigator.push<Product?>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Scanner code-barres')),
          body: MobileScanner(
            onDetect: (cap) async {
              if (done) return;
              final ean = cap.barcodes.firstOrNull?.rawValue;
              if (ean == null || ean.isEmpty) return;
              done = true;
              final p = await widget.coordinator.resolveByEAN(ean);
              if (mounted) Navigator.pop(context, p);
            },
          ),
        ),
      ),
    );
    if (prod != null && mounted) {
      Navigator.pop(context, FoodSearchItem.fromProduct(prod));
    }
  }

  Widget _chip(String value, String label, IconData icon) {
    final selected = _filter == value;
    return ChoiceChip(
      avatar: Icon(icon, size: 16),
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() => _filter = value);
        _runLocalSearch();
      },
    );
  }

  Widget _sourceBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.80;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Pomme, pâtes, recette...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => _runLocalSearch(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.qr_code_scanner),
                    tooltip: 'Scanner un code-barres',
                    onPressed: _scanBarcode,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _chip('all', 'Tout', Icons.apps),
                  if (widget.includeRecipes) ...[
                    const SizedBox(width: 6),
                    _chip('recipes', 'Recettes', Icons.menu_book),
                  ],
                  const SizedBox(width: 6),
                  _chip('mine', 'Mes produits', Icons.inventory_2_outlined),
                  const SizedBox(width: 6),
                  _chip('ciqual', 'Ciqual', Icons.eco_outlined),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        if (_items.isEmpty && _offResults.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: Text('Aucun résultat local. Tape au moins 2 lettres ou scanne un code-barres.'),
                            ),
                          ),
                        ..._items.map((item) {
                          final badgeColor = item.isRecipe
                              ? Colors.lightGreenAccent
                              : (item.product!.source == 'ciqual'
                                  ? Colors.tealAccent
                                  : Colors.amberAccent);
                          final subtitle = item.isRecipe
                              ? '${item.recipe!.servings.toInt()} part(s) • ${item.recipe!.ingredients.length} ingr.'
                              : '${item.product!.brand.isEmpty ? "Aliment brut" : item.product!.brand} • ${item.product!.macrosPer100g.kcal.toInt()} kcal/100g';

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                            ),
                            child: ListTile(
                              leading: SmartImage(
                                pathOrUrl: item.imageUrl,
                                fallbackLabel: item.title,
                                isRecipe: item.isRecipe,
                                width: 46,
                                height: 46,
                              ),
                              title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Row(
                                  children: [
                                    _sourceBadge(item.sourceTag, badgeColor),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.pop(context, item),
                            ),
                          );
                        }),

                        if (_searchCtrl.text.trim().length >= 2) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _loadingOff ? null : _searchOnlineOff,
                            icon: _loadingOff
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.cloud_download_outlined),
                            label: const Text('Chercher avec photos sur Open Food Facts'),
                          ),
                        ],

                        if (_offResults.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.fromLTRB(4, 12, 4, 4),
                            child: Text('Résultats Open Food Facts (mis en cache au clic)', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          ..._offResults.map((p) => Card(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                child: ListTile(
                                  leading: SmartImage(
                                    pathOrUrl: p.imageUrl,
                                    fallbackLabel: p.name,
                                    width: 46,
                                    height: 46,
                                  ),
                                  title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  subtitle: Text('${p.brand} • ${p.macrosPer100g.kcal.toInt()} kcal/100g'),
                                  trailing: const Icon(Icons.download_done_outlined),
                                  onTap: () async {
                                    await widget.coordinator.saveProduct(p);
                                    if (context.mounted) {
                                      Navigator.pop(context, FoodSearchItem.fromProduct(p));
                                    }
                                  },
                                ),
                              )),
                        ],
                        const SizedBox(height: 16),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
