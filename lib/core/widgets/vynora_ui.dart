import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:streambeats/core/theme/app_theme.dart';

/// Saklar efek global. Halaman Performa cukup mengubah nilai-nilai ini
/// (mis. `VynoraFx.glassBlur.value = false` untuk mode Hemat daya) dan
/// seluruh komponen kaca di bawah ini langsung menyesuaikan diri.
class VynoraFx {
  VynoraFx._();

  /// false = kaca buram diganti warna solid translusen (lebih ringan).
  static final ValueNotifier<bool> glassBlur = ValueNotifier<bool>(true);

  /// false = animasi dekoratif (waveform, dsb.) berhenti.
  static final ValueNotifier<bool> smoothMotion = ValueNotifier<bool>(true);

  /// false = kilau "lensa kaca" pada kartu kaca dimatikan.
  static final ValueNotifier<bool> glassLens = ValueNotifier<bool>(true);
}

/// Kartu kaca: blur + warna translusen + garis tepi tipis.
class VynoraGlassCard extends StatelessWidget {
  const VynoraGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
    this.blur = 20,
    this.tint,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;

  /// Warna dasar kaca (mis. dari sampul). Null = putih netral.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return ListenableBuilder(
      listenable: Listenable.merge([VynoraFx.glassBlur, VynoraFx.glassLens]),
      builder: (context, _) {
        final useBlur = VynoraFx.glassBlur.value;
        final lens = VynoraFx.glassLens.value;
        final body = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            color: tint != null
                ? tint!.withValues(alpha: useBlur ? 0.22 : 0.55)
                : AppTheme.surfaceColor,
            border: Border.all(color: AppTheme.outlineColor),
          ),
          child: Stack(
            children: [
              Padding(padding: padding, child: child),
              // Lensa kaca: kilau lembut dari sudut kiri atas.
              if (lens && tint != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: r,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          stops: const [0, 0.38],
                          colors: [
                            Colors.white.withValues(alpha: 0.16),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        return ClipRRect(
          borderRadius: r,
          child: (useBlur && tint != null)
              ? BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                  child: body,
                )
              : body,
        );
      },
    );
  }
}

/// Ikon di dalam kotak membulat berlatar khusus (dipakai di daftar Pengaturan).
class VynoraIconTile extends StatelessWidget {
  const VynoraIconTile({
    super.key,
    required this.icon,
    this.size = 36,
    this.background,
    this.color,
  });

  final IconData icon;
  final double size;
  final Color? background;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background ?? AppTheme.surfaceHighColor,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Icon(icon, size: size * 0.55, color: color ?? AppTheme.softWhite),
      );
}

/// Saklar kustom Vynora dengan animasi geser + haptic.
class VynoraToggle extends StatelessWidget {
  const VynoraToggle({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: value,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(!value);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 52,
            height: 32,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: value ? AppTheme.softWhite : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: value
                  ? null
                  : Border.all(
                      color: AppTheme.softWhite.withValues(alpha: 0.5),
                      width: 1.5),
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: value ? 26 : 20,
                height: value ? 26 : 20,
                margin: EdgeInsets.all(value ? 0 : 3),
                decoration: BoxDecoration(
                  color: value
                      ? AppTheme.themeColor
                      : AppTheme.softWhite.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      );
}

/// Tombol kembali Auvalys: chevron polos di area sentuh 48 dp.
class VynoraBackButton extends StatelessWidget {
  const VynoraBackButton({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.maybePop(context),
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(CupertinoIcons.chevron_back,
                size: 24, color: AppTheme.softWhite),
          ),
        ),
      );
}

/// Kontrol segmen (mis. Audio | Video, Otomatis | Seimbang | Maksimal).
class VynoraSegmented<T> extends StatelessWidget {
  const VynoraSegmented({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.icons,
  }) : assert(values.length == labels.length);

  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;
  final List<IconData>? icons;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.surfaceHighColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.outlineColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < values.length; i++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (values[i] == selected) return;
                    HapticFeedback.selectionClick();
                    onChanged(values[i]);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(19),
                      color: values[i] == selected
                          ? AppTheme.softWhite
                          : Colors.transparent,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icons != null) ...[
                          Icon(
                            icons![i],
                            size: 18,
                            color: values[i] == selected
                                ? AppTheme.themeColor
                                : AppTheme.mutedGray,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          labels[i],
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: values[i] == selected
                                ? AppTheme.themeColor
                                : AppTheme.mutedGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

/// Waveform animasi bergaya Vynora (dipakai di kapsul Dynamic Island,
/// mini player, dan indikator "sedang diputar" pada antrean).
class VynoraWaveform extends StatefulWidget {
  const VynoraWaveform({
    super.key,
    required this.playing,
    this.color,
    this.bars = 5,
    this.height = 18,
    this.barWidth = 3,
  });

  final bool playing;
  final Color? color;
  final int bars;
  final double height;
  final double barWidth;

  @override
  State<VynoraWaveform> createState() => _VynoraWaveformState();
}

class _VynoraWaveformState extends State<VynoraWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  bool get _shouldRun =>
      widget.playing && VynoraFx.smoothMotion.value;

  @override
  void initState() {
    super.initState();
    VynoraFx.smoothMotion.addListener(_sync);
    _sync();
  }

  @override
  void didUpdateWidget(covariant VynoraWaveform old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_shouldRun) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    VynoraFx.smoothMotion.removeListener(_sync);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? AppTheme.vynoraAccent;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => SizedBox(
          height: widget.height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.bars; i++) ...[
                if (i > 0) SizedBox(width: widget.barWidth * 0.7),
                Container(
                  width: widget.barWidth,
                  height: widget.height *
                      (_shouldRun
                          ? 0.3 +
                              0.7 *
                                  (0.5 +
                                      0.5 *
                                          math.sin(_c.value * 2 * math.pi +
                                              i * 1.15))
                          : 0.3),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(widget.barWidth),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
