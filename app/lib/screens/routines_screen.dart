import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../services/nutrition_coordinator.dart';
import '../services/recipe_log_helper.dart';
import '../services/routine_service.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/smart_image.dart';
import '../widgets/unified_food_picker.dart';

class RoutinesScreen extends StatefulWidget {
  final NutritionCoordinator coordinator;
  final RoutineService routineService;

  const RoutinesScreen({
    super.key,
    required this.coordinator,
    required this.routineService,
  });

  @override
  State<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends State<RoutinesScreen> {
  List<MealRoutine> _routines = [];
  bool _globalReminders = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await widget.routineService.loadRoutines();
    final global = await widget.routineService.loadGlobalRemindersEnabled();
    if (!mounted) return;
    setState(() {
      _routines = list;
      _globalReminders = global;
    });
  }

  Future<void> _persist() async {
    await widget.routineService.saveAndScheduleRoutines(
      _routines,
      globalReminders: _globalReminders,
    );
  }

  Future<void> _pickTime(int index) async {
    final r = _routines[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: r.hour, minute: r.minute),
    );
    if (picked == null) return;
    setState(() {
      _routines[index] = r.copyWith(hour: picked.hour, minute: picked.minute);
    });
    await _persist();
  }

  Future<void> _assignPreset(int index) async {
    final r = _routines[index];
    final picked = await showUnifiedFoodPicker(
      context: context,
      coordinator: widget.coordinator,
      title: 'Plat ou aliment habituel (${r.slotLabel})',
      includeRecipes: true,
    );
    if (picked == null || !mounted) return;

    if (picked.isRecipe) {
      final rec = picked.recipe!;
      final ctrl = TextEditingController(
        text: r.servings.toStringAsFixed(
          r.servings == r.servings.roundToDouble() ? 0 : 1,
        ),
      );
      final servings = await showDialog<double>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(rec.title),
          content: TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Portions habituelles'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () => Navigator.pop(
                ctx,
                double.tryParse(ctrl.text.replaceAll(',', '.')) ?? 1.0,
              ),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      );
      if (servings == null || servings <= 0) return;

      setState(() {
        _routines[index] = r.copyWith(clearPreset: true).copyWith(
              recipeId: rec.id,
              label: rec.title,
              imageUrl: rec.imageUrl,
              servings: servings,
              routineEnabled: true,
            );
      });
    } else {
      final p = picked.product!;
      final ctrl = TextEditingController(text: r.weightGrams.toInt().toString());
      final grams = await showDialog<double>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(p.name),
          content: TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Quantité habituelle (g)'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () => Navigator.pop(
                ctx,
                double.tryParse(ctrl.text.replaceAll(',', '.')) ?? 100.0,
              ),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      );
      if (grams == null || grams <= 0) return;

      setState(() {
        _routines[index] = r.copyWith(clearPreset: true).copyWith(
              productId: p.id,
              label: p.name,
              imageUrl: p.imageUrl,
              weightGrams: grams,
              routineEnabled: true,
            );
      });
    }

    await _persist();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Routine ${r.slotLabel} mise à jour.')),
      );
    }
  }

  Future<void> _logRoutineNow(MealRoutine r) async {
    if (_busy || !r.hasPreset) return;
    setState(() => _busy = true);
    try {
      if (r.isRecipe) {
        final rec = await widget.coordinator.db.getRecipeById(r.recipeId!);
        if (rec != null) {
          await RecipeLogHelper.logServings(
            coordinator: widget.coordinator,
            recipe: rec,
            servingsEaten: r.servings,
          );
        }
      } else {
        final prod = await widget.coordinator.db.getProductById(r.productId!);
        if (prod != null) {
          await widget.coordinator.logProduct(prod, r.weightGrams);
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('« ${r.label} » ajouté au Journal.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _fmtTime(MealRoutine r) =>
      '${r.hour.toString().padLeft(2, '0')}:${r.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final accent = LiquidGlassColors.accent(context);

    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Rappels & Routines')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          children: [
            const LiquidGlassSectionHeader(
              title: 'Rappels de saisie (automatiques)',
              subtitle:
                  'Notifications simples pour penser à enregistrer tes repas, même sans routine associée.',
            ),
            LiquidGlassContainer(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(CupertinoIcons.bell_fill, color: accent, size: 20),
                    title: const Text(
                      'Activer les notifications',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: CupertinoSwitch(
                      value: _globalReminders,
                      activeTrackColor: accent,
                      onChanged: (v) async {
                        setState(() => _globalReminders = v);
                        await _persist();
                      },
                    ),
                  ),
                  Divider(indent: 56, color: LiquidGlassColors.separator(context)),
                  ...List.generate(_routines.length, (i) {
                    final r = _routines[i];
                    return Column(
                      children: [
                        if (i > 0)
                          Divider(indent: 56, color: LiquidGlassColors.separator(context)),
                        ListTile(
                          enabled: _globalReminders,
                          leading: Icon(
                            CupertinoIcons.clock,
                            size: 20,
                            color: LiquidGlassColors.secondaryText(context),
                          ),
                          title: Text(r.slotLabel),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                onTap: _globalReminders ? () => _pickTime(i) : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.09),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.12),
                                    ),
                                  ),
                                  child: Text(
                                    _fmtTime(r),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                      color: _globalReminders
                                          ? Colors.white
                                          : LiquidGlassColors.secondaryText(context),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              CupertinoSwitch(
                                value: r.reminderEnabled,
                                activeTrackColor: accent,
                                onChanged: _globalReminders
                                    ? (v) async {
                                        setState(() {
                                          _routines[i] = r.copyWith(reminderEnabled: v);
                                        });
                                        await _persist();
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const LiquidGlassSectionHeader(
              title: 'Routines de repas (optionnel)',
              subtitle:
                  'Associe une recette (ex. « Routine du matin ») ou un aliment habituel à un créneau.',
            ),
            ...List.generate(_routines.length, (i) {
              final r = _routines[i];
              final detail = !r.hasPreset
                  ? 'Aucun plat associé — toucher pour choisir'
                  : (r.isRecipe
                      ? '${r.label} · ${r.servings == r.servings.roundToDouble() ? r.servings.toInt() : r.servings} portion(s)'
                      : '${r.label} · ${r.weightGrams.toInt()} g');

              return LiquidGlassContainer(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: SmartImage(
                        pathOrUrl: r.imageUrl,
                        fallbackLabel: r.hasPreset ? r.label : r.slotLabel,
                        isRecipe: r.isRecipe,
                        width: 48,
                        height: 48,
                        borderRadius: 12,
                      ),
                      title: Text(
                        r.slotLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: LiquidGlassColors.secondaryText(context)),
                      ),
                      trailing: CupertinoSwitch(
                        value: r.routineEnabled && r.hasPreset,
                        activeTrackColor: accent,
                        onChanged: r.hasPreset
                            ? (v) async {
                                setState(() {
                                  _routines[i] = r.copyWith(routineEnabled: v);
                                });
                                await _persist();
                              }
                            : null,
                      ),
                      onTap: () => _assignPreset(i),
                    ),
                    if (r.hasPreset) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _assignPreset(i),
                              icon: const Icon(CupertinoIcons.arrow_right_arrow_left, size: 16),
                              label: const Text('Changer'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: _busy ? null : () => _logRoutineNow(r),
                              icon: const Icon(CupertinoIcons.bolt_fill, size: 16),
                              label: const Text('Logger'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
