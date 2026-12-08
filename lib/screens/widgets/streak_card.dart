import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/screens/widgets/glass_card.dart';
import 'package:streambeats/services/streak/streak_service.dart';

/// Kartu streak di beranda: api animasi, jumlah hari, nama api, dan sisa
/// kuota pemulihan. Ketuk untuk melihat semua jenis api.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<StreakState>(
      valueListenable: StreakService.instance.state,
      builder: (context, s, _) {
        final tier = s.tier;
        final sub = s.count == 0
            ? 'Dengarkan lagu untuk menyalakan api'
            : s.atRisk
                ? 'Dengarkan lagu hari ini agar api tidak padam'
                : tier.name;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: GlassCard(
            radius: 22,
            tint: Color(tier.colors[1]),
            onTap: () => showFlameSheet(context),
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            child: Row(
              children: [
                FlameIcon(tier: tier, size: 58, lit: s.count > 0),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${s.count}',
                            style: const TextStyle(
                              fontSize: 30,
                              height: 1.05,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Flexible(
                            child: Text(
                              'hari berturut-turut',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _RecoveryPill(left: s.recoveriesLeft),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RecoveryPill extends StatelessWidget {
  const _RecoveryPill({required this.left});
  final int left;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$left/${StreakService.maxRecoveries}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          Text(
            'pulih',
            style: TextStyle(
              fontSize: 10,
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showFlameSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _FlameSheet(),
  );
}

class _FlameSheet extends StatelessWidget {
  const _FlameSheet();

  @override
  Widget build(BuildContext context) {
    final s = StreakService.instance.state.value;
    final current = s.tier;
    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, controller) => Container(
        decoration: BoxDecoration(
          color: Default_Theme.themeColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                FlameIcon(tier: current, size: 64, lit: s.count > 0),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s.count} hari',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '${current.name} · rekor ${s.best} hari',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GlassCard(
              radius: 16,
              padding: const EdgeInsets.all(14),
              child: Text(
                'Dengarkan lagu minimal ${StreakService.qualifySeconds} detik '
                'setiap hari. Hari berganti pukul 00.00 WIB. Jika ada hari '
                'yang terlewat, streak dipulihkan otomatis, maksimal '
                '${StreakService.maxRecoveries} kali per hari '
                '(sisa hari ini: ${s.recoveriesLeft}). Kuota kembali penuh '
                'setiap 00.00 WIB.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: Colors.white.withValues(alpha: 0.82),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Jenis api',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            for (final t in kFlameTiers)
              _TierRow(tier: t, active: identical(t, current), count: s.count),
          ],
        ),
      ),
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow({
    required this.tier,
    required this.active,
    required this.count,
  });
  final FlameTier tier;
  final bool active;
  final int count;

  @override
  Widget build(BuildContext context) {
    final unlocked = count >= tier.minDays;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: GlassCard(
        radius: 16,
        selected: active,
        tint: active ? Color(tier.colors[1]) : null,
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        child: Row(
          children: [
            Opacity(
              opacity: unlocked ? 1 : 0.35,
              child: FlameIcon(tier: tier, size: 44, lit: true, animate: false),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tier.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: unlocked ? 1 : 0.6),
                    ),
                  ),
                  Text(
                    tier.blurb,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              tier.minDays == 0 ? 'mulai' : '${tier.minDays}+ hari',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Api animasi tiga lapis (luar, tengah, inti) dengan goyangan dan kilau.
/// Tingkat Pelangi menggeser warna terus-menerus.
class FlameIcon extends StatefulWidget {
  const FlameIcon({
    super.key,
    required this.tier,
    this.size = 56,
    this.lit = true,
    this.animate = true,
  });

  final FlameTier tier;
  final double size;
  final bool lit;
  final bool animate;

  @override
  State<FlameIcon> createState() => _FlameIconState();
}

class _FlameIconState extends State<FlameIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate && widget.lit) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant FlameIcon old) {
    super.didUpdateWidget(old);
    final run = widget.animate && widget.lit;
    if (run && !_c.isAnimating) _c.repeat();
    if (!run && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
            painter: _FlamePainter(
              tier: widget.tier,
              t: _c.value,
              lit: widget.lit,
            ),
          ),
        ),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  _FlamePainter({required this.tier, required this.t, required this.lit});
  final FlameTier tier;
  final double t;
  final bool lit;

  Path _flame(Rect r) {
    final w = r.width, h = r.height, l = r.left, tp = r.top;
    return Path()
      ..moveTo(l + w * .5, tp)
      ..cubicTo(l + w * .62, tp + h * .22, l + w * .95, tp + h * .42,
          l + w * .9, tp + h * .68)
      ..cubicTo(l + w * .86, tp + h * .9, l + w * .68, tp + h, l + w * .5,
          tp + h)
      ..cubicTo(l + w * .32, tp + h, l + w * .14, tp + h * .9, l + w * .1,
          tp + h * .68)
      ..cubicTo(l + w * .06, tp + h * .48, l + w * .28, tp + h * .38,
          l + w * .34, tp + h * .2)
      ..cubicTo(l + w * .4, tp + h * .12, l + w * .45, tp + h * .06,
          l + w * .5, tp)
      ..close();
  }

  List<Color> _colors() {
    if (tier.minDays >= 200) {
      Color hue(double o) =>
          HSVColor.fromAHSV(1, ((t + o) % 1.0) * 360, 0.8, 1).toColor();
      return [hue(0), hue(.33), hue(.66)];
    }
    return [for (final c in tier.colors) Color(c)];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cols = _colors();
    final s = size.width;
    final sway = lit ? math.sin(t * 2 * math.pi) : 0.0;
    final flick = lit ? math.sin(t * 4 * math.pi + 1) : 0.0;

    // Kilau di belakang.
    if (lit) {
      canvas.drawCircle(
        Offset(s * .5, s * .62),
        s * (.42 + flick * .02),
        Paint()
          ..color = cols[1].withValues(alpha: .30)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .16),
      );
    }

    void layer(double scale, double dy, Color a, Color b) {
      final w = s * .78 * scale;
      final h = s * (.92 + flick * .03) * scale;
      final rect = Rect.fromLTWH((s - w) / 2, s * .96 - h - dy, w, h);
      canvas.save();
      canvas.translate(s / 2, s * .96);
      canvas.rotate(sway * .06);
      canvas.translate(-s / 2, -s * .96);
      canvas.drawPath(
        _flame(rect),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [a, b],
          ).createShader(rect),
      );
      canvas.restore();
    }

    layer(1.0, 0, cols[0], cols[1]);
    layer(.72, s * .03, cols[1], cols[2]);
    layer(.42, s * .05, cols[2], Colors.white);
  }

  @override
  bool shouldRepaint(covariant _FlamePainter old) =>
      old.t != t || old.tier != tier || old.lit != lit;
}
