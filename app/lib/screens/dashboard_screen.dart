import 'dart:ui';
import 'package:flutter/material.dart';
import '../domain/models.dart';
import '../services/nutrition_coordinator.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/macro_rings_painter.dart';

class DashboardScreen extends StatefulWidget {
  final NutritionCoordinator coordinator;
  const DashboardScreen({super.key, required this.coordinator});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _periods = [1, 7, 30, 90];
  int _days = 1;
  Macros _avg = const Macros();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await widget.coordinator.db.getRollingDailyAverage(_days);
    if (mounted) setState(() => _avg = res);
  }

  @override
  Widget build(BuildContext context) {
    final rings = [
      RingMetric('Calories', _avg.kcal, 2200, const Color(0xFFFF2D55)),
      RingMetric('Protéines', _avg.proteins, 150, const Color(0xFF34C759)),
      RingMetric('Glucides', _avg.carbs, 240, const Color(0xFF007AFF)),
      RingMetric('Lipides', _avg.fats, 70, const Color(0xFFFF9500)),
      RingMetric('Fibres', _avg.fibers, 30, const Color(0xFFAF52DE)),
    ];

    final selectedPeriodIdx = _periods.indexOf(_days).clamp(0, _periods.length - 1);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Dashboard')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, kLiquidGlassScrollBottomPadding + 24),
          children: [
            LiquidGlassSegmentedControl(
              labels: const ['Auj.', '7 j', '30 j', '90 j'],
              selectedIndex: selectedPeriodIdx,
              onChanged: (i) {
                final nextDays = _periods[i];
                if (nextDays == _days) return;
                setState(() => _days = nextDays);
                _load();
              },
            ),
            const SizedBox(height: 22),
            LiquidGlassContainer(
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              child: Center(child: MacroRingsWidget(metrics: rings)),
            ),
            const SizedBox(height: 18),
            LiquidGlassContainer(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: List.generate(rings.length, (i) {
                  final r = rings[i];
                  return Column(
                    children: [
                      if (i > 0)
                        Divider(
                          indent: 48,
                          endIndent: 16,
                          color: LiquidGlassColors.separator(context),
                        ),
                      ListTile(
                        dense: true,
                        leading: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: r.color,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: r.color.withValues(alpha: 0.45),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                        title: Text(
                          r.label,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                        ),
                        trailing: Text(
                          '${r.current.toStringAsFixed(1)} / ${r.target.toInt()}',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: LiquidGlassColors.secondaryText(context),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
            const SizedBox(height: 14),
            LiquidGlassContainer(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _sub(context, 'Sucres', '${_avg.sugars.toStringAsFixed(1)} g'),
                  _sub(context, 'AG Saturés', '${_avg.saturatedFats.toStringAsFixed(1)} g'),
                  _sub(context, 'Sel', '${_avg.salt.toStringAsFixed(2)} g'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sub(BuildContext context, String label, String val) => Column(
        children: [
          Text(
            val,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: LiquidGlassColors.secondaryText(context),
            ),
          ),
        ],
      );
}
