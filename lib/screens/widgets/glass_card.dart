import 'package:flutter/material.dart';
import 'package:streambeats/core/theme/app_theme.dart';

/// Kartu / chip daftar bergaya Auvalys: permukaan solid (tanpa blur per item,
/// mulus di Android menengah), sudut dari skala 4-28, garis tipis 1 dp.
/// Terpilih = isi tinta penuh (teks di atasnya harus gelap).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.radius = 16,
    this.onTap,
    this.selected = false,
    this.tint,
    this.padding,
    this.color,
  });

  final Widget child;
  final double radius;
  final VoidCallback? onTap;
  final bool selected;
  final Color? tint;
  final EdgeInsetsGeometry? padding;

  /// Warna permukaan; bawaan S1 (kartu). Chip memakai S2.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final r = vynoraShape(radius);
    final fill = selected
        ? (tint ?? Default_Theme.accentColor2)
        : (color ?? Default_Theme.surfaceColor);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        color: fill,
        border: Border.all(
          color: selected ? Colors.transparent : Default_Theme.outlineColor,
          width: 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: Colors.white.withValues(alpha: 0.08),
          highlightColor: Colors.white.withValues(alpha: 0.04),
          child: padding == null
              ? child
              : Padding(padding: padding!, child: child),
        ),
      ),
    );
  }
}
