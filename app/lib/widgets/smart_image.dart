import 'dart:io';
import 'package:flutter/material.dart';

class _FoodVisual {
  final String emoji;
  final Color tint;
  const _FoodVisual(this.emoji, this.tint);
}

_FoodVisual _inferFoodVisual(String label, {bool isRecipe = false}) {
  final s = label.toLowerCase();

  // Boissons & liquides en priorité (ex. "nectar de pommes" != fruit)
  if (s.contains('nectar') || s.contains('jus ') || s.startsWith('jus') || s.contains('smoothie')) {
    return const _FoodVisual('🧃', Color(0xFF4A3518));
  }
  if (s.contains('eau') && !s.contains('gateau') && !s.contains('gâteau') && !s.contains('château')) {
    return const _FoodVisual('💧', Color(0xFF17354A));
  }
  if (s.contains('café') || s.contains('cafe') || s.contains('expresso')) {
    return const _FoodVisual('☕', Color(0xFF3E2B20));
  }
  if (s.contains('thé') || s.contains('infusion') || s.contains('tisane')) {
    return const _FoodVisual('🍵', Color(0xFF223D28));
  }
  if (s.contains('lait') && !s.contains('chocolat')) {
    return const _FoodVisual('🥛', Color(0xFF2C343A));
  }

  // Pâtisseries / viennoiseries (ex. "chausson aux pommes", "galette")
  if (s.contains('chausson') || s.contains('croissant') || s.contains('brioche') || s.contains('viennois')) {
    return const _FoodVisual('🥐', Color(0xFF4B371D));
  }
  if (s.contains('galette') || s.contains('tarte') || s.contains('crumble') || s.contains('tourte')) {
    return const _FoodVisual('🥧', Color(0xFF4C331F));
  }
  if (s.contains('gâteau') || s.contains('gateau') || s.contains('cake') || s.contains('brownie') || s.contains('muffin')) {
    return const _FoodVisual('🍰', Color(0xFF4A2C38));
  }
  if (s.contains('chocolat') || s.contains('cacao')) {
    return const _FoodVisual('🍫', Color(0xFF3B261E));
  }
  if (s.contains('compote')) {
    return const _FoodVisual('🥣', Color(0xFF423A1C));
  }

  // Féculents & légumes racines ("pomme de terre" avant "pomme")
  if (s.contains('pomme de terre') || s.contains('patate') || s.contains('purée') || s.contains('puree')) {
    return const _FoodVisual('🥔', Color(0xFF43371E));
  }
  if (s.contains('pâte') || s.contains('pate ') || s.contains('spaghetti') || s.contains('tagliatelle') || s.contains('penne') || s.contains('carbonara') || s.contains('bolognaise')) {
    return const _FoodVisual('🍝', Color(0xFF48351C));
  }
  if (s.contains('riz') || s.contains('risotto')) {
    return const _FoodVisual('🍚', Color(0xFF2E3830));
  }
  if (s.contains('pain') || s.contains('baguette') || s.contains('biscotte') || s.contains('toast') || s.contains('pâte feuilletée')) {
    return const _FoodVisual('🍞', Color(0xFF473620));
  }
  if (s.contains('pizza')) {
    return const _FoodVisual('🍕', Color(0xFF4A2B1F));
  }

  // Fruits
  if (s.contains('pomme')) {
    return const _FoodVisual('🍎', Color(0xFF4B2222));
  }
  if (s.contains('banane')) {
    return const _FoodVisual('🍌', Color(0xFF494119));
  }
  if (s.contains('orange') || s.contains('clémentine') || s.contains('mandarine')) {
    return const _FoodVisual('🍊', Color(0xFF4E3019));
  }
  if (s.contains('fraise') || s.contains('framboise') || s.contains('cerise')) {
    return const _FoodVisual('🍓', Color(0xFF4A202B));
  }
  if (s.contains('poire')) {
    return const _FoodVisual('🍐', Color(0xFF34421F));
  }
  if (s.contains('raisin')) {
    return const _FoodVisual('🍇', Color(0xFF362445));
  }

  // Protéines & produits laitiers
  if (s.contains('poulet') || s.contains('dinde') || s.contains('volaille')) {
    return const _FoodVisual('🍗', Color(0xFF493220));
  }
  if (s.contains('bœuf') || s.contains('boeuf') || s.contains('steak') || s.contains('porc') || s.contains('jambon') || s.contains('pancetta') || s.contains('lardon')) {
    return const _FoodVisual('🥩', Color(0xFF4A2424));
  }
  if (s.contains('saumon') || s.contains('thon') || s.contains('cabillaud') || s.contains('poisson') || s.contains('colin')) {
    return const _FoodVisual('🐟', Color(0xFF1D3847));
  }
  if (s.contains('œuf') || s.contains('oeuf') || s.contains('omelette')) {
    return const _FoodVisual('🥚', Color(0xFF3F3B2B));
  }
  if (s.contains('fromage') || s.contains('emmental') || s.contains('parmesan') || s.contains('comté') || s.contains('gruyère') || s.contains('beurre')) {
    return const _FoodVisual('🧀', Color(0xFF4B421D));
  }
  if (s.contains('yaourt') || s.contains('skyr') || s.contains('fromage blanc') || s.contains('crème')) {
    return const _FoodVisual('🍦', Color(0xFF2F373B));
  }

  // Légumes
  if (s.contains('tomate')) {
    return const _FoodVisual('🍅', Color(0xFF4A231E));
  }
  if (s.contains('carotte')) {
    return const _FoodVisual('🥕', Color(0xFF4C2E1A));
  }
  if (s.contains('salade') || s.contains('épinard') || s.contains('brocoli') || s.contains('haricot vert') || s.contains('légume') || s.contains('courgette')) {
    return const _FoodVisual('🥗', Color(0xFF213C24));
  }
  if (s.contains('oignon') || s.contains('ail')) {
    return const _FoodVisual('🧅', Color(0xFF3E3030));
  }

  if (isRecipe) {
    return const _FoodVisual('🍽️', Color(0xFF253B27));
  }
  return const _FoodVisual('🥗', Color(0xFF263326));
}

class SmartImage extends StatelessWidget {
  final String pathOrUrl;
  final String fallbackLabel;
  final double width;
  final double height;
  final double borderRadius;
  final bool isRecipe;
  final IconData? fallbackIcon;
  final BoxFit fit;
  final bool showBorder;

  const SmartImage({
    super.key,
    required this.pathOrUrl,
    this.fallbackLabel = '',
    this.width = 46,
    this.height = 46,
    this.borderRadius = 10,
    this.isRecipe = false,
    this.fallbackIcon,
    this.fit = BoxFit.cover,
    this.showBorder = true,
  });

  Widget _buildFallback(BuildContext context) {
    final borderColor = Colors.white.withValues(alpha: 0.14);
    if (fallbackLabel.trim().isNotEmpty) {
      final vis = _inferFoodVisual(fallbackLabel, isRecipe: isRecipe);
      final shortest = width.isFinite && height.isFinite ? (width < height ? width : height) : 48.0;
      return Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: vis.tint,
          borderRadius: BorderRadius.circular(borderRadius),
          border: showBorder ? Border.all(color: borderColor, width: 1) : null,
        ),
        child: Text(
          vis.emoji,
          style: TextStyle(fontSize: (shortest * 0.50).clamp(16.0, 44.0)),
        ),
      );
    }

    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder ? Border.all(color: borderColor, width: 1) : null,
      ),
      child: Icon(
        fallbackIcon ?? (isRecipe ? Icons.restaurant : Icons.fastfood),
        size: (width.isFinite ? width * 0.45 : 28.0).clamp(18.0, 40.0).toDouble(),
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (pathOrUrl.trim().isEmpty) {
      return _buildFallback(context);
    }

    final isUrl = pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://');
    final image = isUrl
        ? Image.network(
            pathOrUrl,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _buildFallback(context),
            loadingBuilder: (ctx, child, progress) {
              if (progress == null) return child;
              return _buildFallback(ctx);
            },
          )
        : Image.file(
            File(pathOrUrl),
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _buildFallback(context),
          );

    final borderColor = Colors.white.withValues(alpha: 0.14);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder ? Border.all(color: borderColor, width: 1) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius > 0 ? borderRadius - 1 : 0),
        child: image,
      ),
    );
  }
}
