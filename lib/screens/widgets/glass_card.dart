import 'package:flutter/material.dart';
import 'package:streambeats/core/theme/app_theme.dart';

/// Kaca ringan untuk kartu/chip di daftar (tanpa BackdropFilter per item,
/// supaya tetap mulus di Android menengah): isian putih tembus pandang
/// bergradasi, sorot tipis di atas, dan bingkai halus.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.radius = 18,
    this.onTap,
    this.selected = false,
    this.tint,
    this.padding,
  });

  final Widget child;
  final double radius;
  final VoidCallback? onTap;
  final bool selected;
  final Color? tint;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final r = vynoraShape(radius);
    final base = tint ?? Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        color: base.withValues(alpha: selected ? 0.16 : 0.065),
        border: Border.all(
          color: Colors.white.withValues(alpha: selected ? 0.30 : 0.09),
          width: 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: Colors.white.withValues(alpha: 0.10),
          highlightColor: Colors.white.withValues(alpha: 0.05),
          child: padding == null
              ? child
              : Padding(padding: padding!, child: child),
        ),
      ),
    );
  }
}
