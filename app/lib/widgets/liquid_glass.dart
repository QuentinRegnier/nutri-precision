import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/liquid_glass_theme.dart';

/// Marge basse standard à laisser sur les listes pour défiler proprement sous la Tab Bar flottante.
const double kLiquidGlassScrollBottomPadding = 120.0;

class LiquidGlassBackdrop extends StatelessWidget {
  final Widget child;
  const LiquidGlassBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? Colors.black : const Color(0xFFF2F2F7),
        gradient: isDark
            ? const RadialGradient(
                center: Alignment(0.0, -1.05),
                radius: 1.35,
                colors: [
                  Color(0xFF0E1B30),
                  Color(0xFF060910),
                  Color(0xFF000000),
                ],
                stops: [0.0, 0.42, 1.0],
              )
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFEAF2FF), Color(0xFFF2F2F7)],
                stops: [0.0, 0.35],
              ),
      ),
      child: child,
    );
  }
}

class _SpecularRimPainter extends CustomPainter {
  final double borderRadius;
  final double strokeWidth;
  final bool isDark;
  final Color? tint;

  const _SpecularRimPainter({
    required this.borderRadius,
    required this.strokeWidth,
    required this.isDark,
    this.tint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(borderRadius),
    );
    final highlight = tint ?? (isDark ? Colors.white : Colors.white);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                highlight.withValues(alpha: 0.34),
                highlight.withValues(alpha: 0.08),
                highlight.withValues(alpha: 0.04),
                highlight.withValues(alpha: 0.18),
              ]
            : [
                Colors.white.withValues(alpha: 0.90),
                Colors.black.withValues(alpha: 0.07),
                Colors.black.withValues(alpha: 0.05),
                Colors.white.withValues(alpha: 0.70),
              ],
        stops: const [0.0, 0.35, 0.70, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter old) =>
      old.borderRadius != borderRadius ||
      old.strokeWidth != strokeWidth ||
      old.isDark != isDark ||
      old.tint != tint;
}

class LiquidGlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blurSigma;
  final Color? tint;
  final bool elevated;

  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.padding,
    this.margin,
    this.blurSigma = 22,
    this.tint,
    this.elevated = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseTint = tint ?? (isDark ? const Color(0xFF1D1D24) : Colors.white);

    Widget glass = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: CustomPaint(
          foregroundPainter: _SpecularRimPainter(
            borderRadius: borderRadius,
            strokeWidth: 1.0,
            isDark: isDark,
            tint: tint,
          ),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        baseTint.withValues(alpha: tint != null ? 0.34 : 0.62),
                        baseTint.withValues(alpha: tint != null ? 0.18 : 0.42),
                      ]
                    : [
                        baseTint.withValues(alpha: tint != null ? 0.22 : 0.80),
                        baseTint.withValues(alpha: tint != null ? 0.12 : 0.62),
                      ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );

    if (elevated) {
      glass = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.50 : 0.14),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: glass,
      );
    }

    if (margin != null) {
      return Padding(padding: margin!, child: glass);
    }
    return glass;
  }
}

class LiquidGlassIconButton extends StatelessWidget {
  final IconData icon;
  final String? tooltip;
  final VoidCallback? onPressed;
  final bool loading;
  final Color? iconColor;

  const LiquidGlassIconButton({
    super.key,
    required this.icon,
    this.tooltip,
    this.onPressed,
    this.loading = false,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final btn = GestureDetector(
      onTap: loading || onPressed == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onPressed!();
            },
      child: LiquidGlassContainer(
        borderRadius: 999,
        blurSigma: 18,
        padding: const EdgeInsets.all(9),
        child: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: LiquidGlassColors.accent(context),
                ),
              )
            : Icon(
                icon,
                size: 20,
                color: iconColor ?? (isDark ? Colors.white : const Color(0xFF1C1C1E)),
              ),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}

class LiquidGlassPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? tint;

  const LiquidGlassPillButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final accent = tint ?? LiquidGlassColors.accent(context);
    return GestureDetector(
      onTap: onPressed == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onPressed!();
            },
      child: LiquidGlassContainer(
        borderRadius: 999,
        blurSigma: 26,
        tint: accent,
        elevated: true,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 17),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: Colors.white),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LiquidGlassSegmentedControl extends StatelessWidget {
  final List<String> labels;
  final List<IconData>? icons;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const LiquidGlassSegmentedControl({
    super.key,
    required this.labels,
    this.icons,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LiquidGlassContainer(
      borderRadius: 999,
      blurSigma: 20,
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: 40,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final count = labels.length;
            final segWidth = constraints.maxWidth / count;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  left: segWidth * selectedIndex,
                  top: 0,
                  bottom: 0,
                  width: segWidth,
                  child: CustomPaint(
                    foregroundPainter: _SpecularRimPainter(
                      borderRadius: 999,
                      strokeWidth: 0.9,
                      isDark: isDark,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? [
                                  Colors.white.withValues(alpha: 0.22),
                                  Colors.white.withValues(alpha: 0.11),
                                ]
                              : [
                                  Colors.white,
                                  Colors.white.withValues(alpha: 0.92),
                                ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(count, (i) {
                    final active = i == selectedIndex;
                    final fg = active
                        ? (isDark ? Colors.white : const Color(0xFF1C1C1E))
                        : LiquidGlassColors.secondaryText(context);
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i != selectedIndex) {
                            HapticFeedback.selectionClick();
                            onChanged(i);
                          }
                        },
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (icons != null && i < icons!.length) ...[
                                  Icon(icons![i], size: 15, color: fg),
                                  const SizedBox(width: 5),
                                ],
                                Flexible(
                                  child: Text(
                                    labels[i],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 13,
                                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class LiquidGlassSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const LiquidGlassSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
              color: LiquidGlassColors.secondaryText(context),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 13,
                color: LiquidGlassColors.secondaryText(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LiquidGlassTabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const LiquidGlassTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

class LiquidGlassTabBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<LiquidGlassTabItem> items;

  const LiquidGlassTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = LiquidGlassColors.accent(context);
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset > 0 ? bottomInset : 12),
      child: LiquidGlassContainer(
        borderRadius: 34,
        blurSigma: 30,
        elevated: true,
        padding: const EdgeInsets.all(5),
        child: SizedBox(
          height: 58,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final count = items.length;
              final itemWidth = constraints.maxWidth / count;

              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    left: itemWidth * selectedIndex,
                    top: 0,
                    bottom: 0,
                    width: itemWidth,
                    child: CustomPaint(
                      foregroundPainter: _SpecularRimPainter(
                        borderRadius: 29,
                        strokeWidth: 1.0,
                        isDark: isDark,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(29),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? [
                                    Colors.white.withValues(alpha: 0.22),
                                    Colors.white.withValues(alpha: 0.09),
                                  ]
                                : [
                                    Colors.white.withValues(alpha: 0.96),
                                    Colors.white.withValues(alpha: 0.78),
                                  ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(count, (i) {
                      final item = items[i];
                      final active = i == selectedIndex;
                      final color = active
                          ? accent
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.68)
                              : const Color(0xFF5A5A60));

                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (i != selectedIndex) {
                              HapticFeedback.selectionClick();
                              onSelected(i);
                            }
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                duration: const Duration(milliseconds: 200),
                                scale: active ? 1.06 : 1.0,
                                child: Icon(
                                  active ? item.activeIcon : item.icon,
                                  size: 22,
                                  color: color,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                                  letterSpacing: -0.1,
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
