import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import '../domain/models.dart';
import '../services/nutrition_coordinator.dart';
import '../services/pdf_export_service.dart';
import '../services/recipe_log_helper.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/smart_image.dart';
import '../widgets/unified_food_picker.dart';
import 'create_product_screen.dart';

class JournalScreen extends StatefulWidget {
  final NutritionCoordinator coordinator;
  const JournalScreen({super.key, required this.coordinator});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  List<ConsumptionLog> _logs = [];
  bool _localeReady = false;
  bool _loggingBusy = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await initializeDateFormatting('fr_FR', null);
    if (mounted) setState(() => _localeReady = true);
    await _load();
  }

  Future<void> _load() async {
    final data = await widget.coordinator.db.listLogs();
    if (mounted) setState(() => _logs = data);
  }

  Future<void> _exportPdf() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: now.subtract(const Duration(days: 7)),
        end: now,
      ),
      helpText: 'Période à exporter (PDF)',
    );
    if (range == null || !mounted) return;

    await PdfExportService.exportDietitianReport(
      coordinator: widget.coordinator,
      start: range.start,
      end: range.end,
    );
  }

  Future<void> _openCreateProduct() async {
    final created = await Navigator.push<Product?>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateProductScreen(coordinator: widget.coordinator),
      ),
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Produit « ${created.name} » enregistré.')),
      );
    }
  }

  Future<void> _openQuickLogger() async {
    if (_loggingBusy) return;
    final picked = await showUnifiedFoodPicker(
      context: context,
      coordinator: widget.coordinator,
      title: 'Logger un aliment ou un plat',
      includeRecipes: true,
    );
    if (picked == null || !mounted) return;

    if (picked.isRecipe) {
      await _promptAndLogRecipe(picked.recipe!);
    } else {
      await _promptAndLogProduct(picked.product!);
    }
  }

  Future<void> _promptAndLogProduct(Product prod) async {
    final weightCtrl = TextEditingController(text: '100');
    final w = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            SmartImage(
              pathOrUrl: prod.imageUrl,
              fallbackLabel: prod.name,
              width: 38,
              height: 38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(prod.name, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: weightCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Grammes consommés'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [50, 100, 150, 200, 250].map((g) {
                return ActionChip(
                  label: Text('$g g'),
                  onPressed: () => weightCtrl.text = '$g',
                );
              }).toList(),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              double.tryParse(weightCtrl.text.replaceAll(',', '.')),
            ),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    if (w == null || w <= 0) return;

    setState(() => _loggingBusy = true);
    try {
      await widget.coordinator.logProduct(prod, w);
      await _load();
    } finally {
      if (mounted) setState(() => _loggingBusy = false);
    }
  }

  Future<void> _promptAndLogRecipe(Recipe recipe) async {
    final portionsCtrl = TextEditingController(text: '1');
    final portions = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            SmartImage(
              pathOrUrl: recipe.imageUrl,
              fallbackLabel: recipe.title,
              isRecipe: true,
              width: 38,
              height: 38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(recipe.title, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: TextField(
          controller: portionsCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Nombre de portions mangées'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              double.tryParse(portionsCtrl.text.replaceAll(',', '.')),
            ),
            child: const Text('Logger'),
          ),
        ],
      ),
    );
    if (portions == null || portions <= 0) return;

    setState(() => _loggingBusy = true);
    try {
      await RecipeLogHelper.logServings(
        coordinator: widget.coordinator,
        recipe: recipe,
        servingsEaten: portions,
      );
      await _load();
    } finally {
      if (mounted) setState(() => _loggingBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tf = _localeReady ? DateFormat('HH:mm', 'fr_FR') : DateFormat('HH:mm');
    final df = _localeReady ? DateFormat('EEEE d MMMM', 'fr_FR') : DateFormat('dd/MM');

    final Map<String, List<ConsumptionLog>> grouped = {};
    for (final l in _logs) {
      final day = df.format(l.consumedAt);
      grouped.putIfAbsent(day, () => []).add(l);
    }
    final dayEntries = grouped.entries.toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Journal'),
        actions: [
          LiquidGlassIconButton(
            icon: CupertinoIcons.plus,
            tooltip: 'Créer un produit',
            onPressed: _openCreateProduct,
          ),
          const SizedBox(width: 8),
          LiquidGlassIconButton(
            icon: CupertinoIcons.square_arrow_up,
            tooltip: 'Exporter PDF (diététicienne)',
            onPressed: _exportPdf,
          ),
          const SizedBox(width: 14),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _load,
            child: _logs.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(20, 120, 20, 180),
                    children: [
                      LiquidGlassContainer(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Icon(
                              CupertinoIcons.clock,
                              size: 40,
                              color: LiquidGlassColors.secondaryText(context),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Aucune prise enregistrée',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Appuie sur + Logger pour ajouter un aliment ou un plat.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: LiquidGlassColors.secondaryText(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 175),
                    itemCount: dayEntries.length,
                    itemBuilder: (_, idx) {
                      final entry = dayEntries[idx];
                      final items = entry.value;
                      final dayKcal = items.fold<double>(0, (s, e) => s + e.macros.kcal);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    entry.key.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.7,
                                      color: LiquidGlassColors.secondaryText(context),
                                    ),
                                  ),
                                  Text(
                                    '${dayKcal.toInt()} kcal',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                      color: LiquidGlassColors.accent(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            LiquidGlassContainer(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Column(
                                children: List.generate(items.length, (i) {
                                  final l = items[i];
                                  return Column(
                                    children: [
                                      if (i > 0)
                                        Divider(
                                          indent: 72,
                                          endIndent: 16,
                                          color: LiquidGlassColors.separator(context),
                                        ),
                                      ListTile(
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 4,
                                        ),
                                        leading: SmartImage(
                                          pathOrUrl: l.imageUrl,
                                          fallbackLabel: l.label,
                                          isRecipe: l.recipeId != null,
                                          width: 46,
                                          height: 46,
                                          borderRadius: 12,
                                        ),
                                        title: Text(
                                          l.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 15,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '${tf.format(l.consumedAt)}  ·  ${l.consumedWeightGrams.toInt()} g  ·  ${l.macros.kcal.toInt()} kcal',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                            color: LiquidGlassColors.secondaryText(context),
                                          ),
                                        ),
                                        trailing: IconButton(
                                          icon: Icon(
                                            CupertinoIcons.trash,
                                            size: 19,
                                            color: LiquidGlassColors.destructive(context),
                                          ),
                                          tooltip: 'Supprimer cette entrée',
                                          onPressed: () async {
                                            await widget.coordinator.deleteLog(l.id);
                                            await _load();
                                          },
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Positioned(
            right: 18,
            bottom: MediaQuery.of(context).padding.bottom + 84,
            child: LiquidGlassPillButton(
              icon: CupertinoIcons.plus,
              label: 'Logger',
              onPressed: _loggingBusy ? null : _openQuickLogger,
            ),
          ),
        ],
      ),
    );
  }
}
