import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../services/nutrition_coordinator.dart';
import '../services/routine_service.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';
import 'routines_screen.dart';

class ProfileHealthScreen extends StatefulWidget {
  final NutritionCoordinator coordinator;
  final RoutineService routineService;

  const ProfileHealthScreen({
    super.key,
    required this.coordinator,
    required this.routineService,
  });

  @override
  State<ProfileHealthScreen> createState() => _ProfileHealthScreenState();
}

class _ProfileHealthScreenState extends State<ProfileHealthScreen> {
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  String? _sex;
  bool _confirmed = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadFromHealth();
  }

  @override
  void dispose() {
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFromHealth() async {
    setState(() => _loading = true);
    try {
      final profile = await widget.coordinator.health.readBodyMetrics();
      if (!mounted) return;
      setState(() {
        _sex = profile.sex;
        if (profile.heightCm != null) {
          _heightCtrl.text = profile.heightCm!.toStringAsFixed(1);
        }
        if (profile.weightKg != null) {
          _weightCtrl.text = profile.weightKg!.toStringAsFixed(1);
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _syncAndReloadFromHealth() async {
    FocusScope.of(context).unfocus();
    await widget.coordinator.health.requestPermissions();
    await _loadFromHealth();
  }

  Future<void> _saveToHealth() async {
    FocusScope.of(context).unfocus();
    final h = double.tryParse(_heightCtrl.text.trim().replaceAll(',', '.'));
    final w = double.tryParse(_weightCtrl.text.trim().replaceAll(',', '.'));

    if (h == null && w == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Veuillez saisir au moins une valeur valide.')),
        );
      }
      return;
    }

    try {
      await widget.coordinator.health.writeBodyMetrics(heightCm: h, weightKg: w);
      if (!mounted) return;
      setState(() => _confirmed = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil mis à jour dans Apple Santé.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de la mise à jour Apple Santé : $e')),
      );
    }
  }

  void _openRoutines() {
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoutinesScreen(
          coordinator: widget.coordinator,
          routineService: widget.routineService,
        ),
      ),
    );
  }

  String _formatSex(String? sex) {
    switch (sex) {
      case 'male':
        return 'Homme';
      case 'female':
        return 'Femme';
      case 'other':
        return 'Autre';
      default:
        return 'Non renseigné';
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = LiquidGlassColors.accent(context);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Profil & Apple Santé'),
          actions: [
            LiquidGlassIconButton(
              icon: CupertinoIcons.refresh,
              loading: _loading,
              tooltip: 'Relire Apple Santé',
              onPressed: _loading ? null : _syncAndReloadFromHealth,
            ),
            const SizedBox(width: 14),
          ],
        ),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, kLiquidGlassScrollBottomPadding),
          children: [
            LiquidGlassContainer(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: LiquidGlassColors.healthPink.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      CupertinoIcons.heart_fill,
                      color: LiquidGlassColors.healthPink,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Données Apple Santé',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Sexe : ${_formatSex(_sex)}  ·  '
                          'Taille : ${_heightCtrl.text.isEmpty ? "—" : "${_heightCtrl.text} cm"}  ·  '
                          'Poids : ${_weightCtrl.text.isEmpty ? "—" : "${_weightCtrl.text} kg"}',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: LiquidGlassColors.secondaryText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const LiquidGlassSectionHeader(title: 'Vérification & mesures'),
            LiquidGlassContainer(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () {
                            FocusScope.of(context).unfocus();
                            setState(() => _confirmed = true);
                          },
                          icon: Icon(
                            _confirmed
                                ? CupertinoIcons.checkmark_circle_fill
                                : CupertinoIcons.checkmark,
                            size: 17,
                          ),
                          label: Text(_confirmed ? 'Confirmé' : 'C\'est exact'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() => _confirmed = false),
                          child: const Text('Modifier'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _heightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Taille (cm)'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _weightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    decoration: const InputDecoration(labelText: 'Poids (kg)'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _saveToHealth,
                    icon: const Icon(CupertinoIcons.checkmark_alt, size: 19),
                    label: const Text('Mettre à jour Apple Santé'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),
            const LiquidGlassSectionHeader(title: 'Automatisation'),
            LiquidGlassContainer(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(CupertinoIcons.bell_fill, color: accent, size: 20),
                ),
                title: const Text(
                  'Rappels & Routines',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Notifications automatiques et plats habituels',
                  style: TextStyle(color: LiquidGlassColors.secondaryText(context)),
                ),
                trailing: Icon(
                  CupertinoIcons.chevron_right,
                  size: 18,
                  color: LiquidGlassColors.secondaryText(context),
                ),
                onTap: _openRoutines,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
