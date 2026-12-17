import 'package:flutter/material.dart';
import '../services/routine_service.dart';
import 'smart_image.dart';

enum RoutinePromptAction { yesLog, noOther, didNotEat }

class RoutinePromptSheet extends StatelessWidget {
  final MealRoutine routine;
  final String? imageUrl;

  const RoutinePromptSheet({
    super.key,
    required this.routine,
    this.imageUrl,
  });

  String _formatQuantity() {
    if (routine.isRecipe) {
      final s = routine.servings;
      final txt = s == s.roundToDouble()
          ? s.toInt().toString()
          : s.toStringAsFixed(1).replaceAll('.', ',');
      return '$txt portion${s >= 2 ? 's' : ''}';
    }
    final g = routine.weightGrams;
    final txt = g == g.roundToDouble()
        ? g.toInt().toString()
        : g.toStringAsFixed(1).replaceAll('.', ',');
    return '$txt g';
  }

  @override
  Widget build(BuildContext context) {
    final displayTitle =
        routine.label.isNotEmpty ? routine.label : routine.slotLabel;
    final effectiveImage =
        (imageUrl != null && imageUrl!.isNotEmpty) ? imageUrl! : routine.imageUrl;
    final kindLabel = routine.isRecipe ? 'Recette' : 'Aliment';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Créneau ${routine.slotLabel.toLowerCase()}',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'As-tu mangé ça ce ${routine.slotLabel.toLowerCase()} ?',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SmartImage(
                pathOrUrl: effectiveImage,
                fallbackLabel: displayTitle,
                isRecipe: routine.isRecipe,
                width: 52,
                height: 52,
                borderRadius: 10,
              ),
              title: Text(
                displayTitle,
                style: const TextStyle(fontWeight: FontWeight.bold),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '$kindLabel • Quantité récurrente : ${_formatQuantity()}',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.check),
              label: const Text('Oui, ajouter au journal'),
              onPressed: () => Navigator.pop(context, RoutinePromptAction.yesLog),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.edit),
              label: const Text('Non, ajouter autre chose'),
              onPressed: () => Navigator.pop(context, RoutinePromptAction.noOther),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context, RoutinePromptAction.didNotEat),
              child: const Text('Je n\'ai pas mangé'),
            ),
          ],
        ),
      ),
    );
  }
}
