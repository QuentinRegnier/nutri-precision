import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'data/icloud_vault_store.dart';
import 'data/local_db.dart';
import 'infra/off_client.dart';
import 'infra/recipe_parser.dart';
import 'screens/dashboard_screen.dart';
import 'screens/journal_screen.dart';
import 'screens/profile_health_screen.dart';
import 'screens/scan_to_map_screen.dart';
import 'screens/vault_screen.dart';
import 'services/health_service.dart';
import 'services/nutrition_coordinator.dart';
import 'services/recipe_log_helper.dart';
import 'services/routine_service.dart';
import 'theme/liquid_glass_theme.dart';
import 'widgets/liquid_glass.dart';
import 'widgets/routine_prompt_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR', null);
  runApp(const NutriPrecisionApp());
}

class NutriPrecisionApp extends StatelessWidget {
  const NutriPrecisionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NutriPrecision',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: LiquidGlassTheme.light(),
      darkTheme: LiquidGlassTheme.dark(),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _idx = 0;
  int _refreshTick = 0;
  bool _loggingRoutine = false;
  late final NutritionCoordinator _coordinator;
  final RoutineService _routines = RoutineService();

  static const _tabs = [
    LiquidGlassTabItem(
      icon: CupertinoIcons.chart_pie,
      activeIcon: CupertinoIcons.chart_pie_fill,
      label: 'Dashboard',
    ),
    LiquidGlassTabItem(
      icon: CupertinoIcons.clock,
      activeIcon: CupertinoIcons.clock_fill,
      label: 'Journal',
    ),
    LiquidGlassTabItem(
      icon: CupertinoIcons.book,
      activeIcon: CupertinoIcons.book_fill,
      label: 'Recettes',
    ),
    LiquidGlassTabItem(
      icon: CupertinoIcons.person_crop_circle,
      activeIcon: CupertinoIcons.person_crop_circle_fill,
      label: 'Profil',
    ),
    LiquidGlassTabItem(
      icon: CupertinoIcons.cloud,
      activeIcon: CupertinoIcons.cloud_fill,
      label: 'Coffre',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _coordinator = NutritionCoordinator(
      db: LocalDatabase(),
      vault: ICloudVaultStore(),
      off: OpenFoodFactsClient(),
      parser: RecipeParser(),
      health: HealthService(),
    );
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _coordinator.health.requestPermissions();
    await _routines.init();
    final list = await _routines.loadRoutines();
    await _routines.saveAndScheduleRoutines(list);
    await _checkStartupRoutine(list);
  }

  Future<void> _checkStartupRoutine(List<MealRoutine> routines) async {
    final now = DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;

    for (final r in routines) {
      if (!r.routineEnabled || !r.hasPreset) continue;
      final slotMinutes = r.hour * 60 + r.minute;
      final isSlotWindow =
          nowMinutes >= slotMinutes && nowMinutes < (slotMinutes + 180);
      if (!isSlotWindow) continue;
      if (await _routines.isDismissedToday(r.id)) continue;
      if (!mounted) return;

      final recipe = r.isRecipe
          ? await _coordinator.db.getRecipeById(r.recipeId!)
          : null;
      final product = (!r.isRecipe && r.productId != null)
          ? await _coordinator.db.getProductById(r.productId!)
          : null;

      if (recipe == null && product == null) {
        await _routines.markDismissedToday(r.id);
        continue;
      }

      final currentImage = r.isRecipe
          ? (recipe?.imageUrl ?? '')
          : (product?.imageUrl ?? '');
      final resolvedImage =
          currentImage.isNotEmpty ? currentImage : r.imageUrl;
      final displayLabel = r.label.isNotEmpty
          ? r.label
          : (recipe?.title ?? product?.name ?? r.slotLabel);

      if (!mounted) return;
      final action = await showModalBottomSheet<RoutinePromptAction>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => RoutinePromptSheet(
          routine: r,
          imageUrl: resolvedImage.isEmpty ? null : resolvedImage,
        ),
      );

      if (!mounted) return;
      if (action == RoutinePromptAction.yesLog) {
        if (_loggingRoutine) continue;
        _loggingRoutine = true;
        try {
          if (r.isRecipe && recipe != null) {
            await RecipeLogHelper.logServings(
              coordinator: _coordinator,
              recipe: recipe,
              servingsEaten: r.servings,
            );
          } else if (product != null) {
            await _coordinator.logProduct(product, r.weightGrams);
          }
          await _routines.markDismissedToday(r.id);
          if (mounted) {
            setState(() => _refreshTick++);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('« $displayLabel » ajouté au Journal.')),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Erreur lors de l\'ajout : $e')),
            );
          }
        } finally {
          _loggingRoutine = false;
        }
      } else if (action == RoutinePromptAction.didNotEat) {
        await _routines.markDismissedToday(r.id);
      } else if (action == RoutinePromptAction.noOther) {
        setState(() => _idx = 1);
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(
        key: ValueKey('dash-$_refreshTick'),
        coordinator: _coordinator,
      ),
      JournalScreen(
        key: ValueKey('journal-$_refreshTick'),
        coordinator: _coordinator,
      ),
      ScanToMapScreen(coordinator: _coordinator),
      ProfileHealthScreen(coordinator: _coordinator, routineService: _routines),
      VaultScreen(coordinator: _coordinator),
    ];

    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: screens[_idx],
        bottomNavigationBar: LiquidGlassTabBar(
          selectedIndex: _idx,
          onSelected: (i) => setState(() => _idx = i),
          items: _tabs,
        ),
      ),
    );
  }
}
