import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:streambeats/core/icons/vynora_icon.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/screens/widgets/glass_card.dart';
import 'package:streambeats/services/streak/streak_service.dart';

const _grayCols = <Color>[Color(0xFF4A4F57), Color(0xFF7C838D), Color(0xFFB9BFC7)];

int _tierIndex(FlameTier t) {
  final i = kFlameTiers.indexOf(t);
  return i < 0 ? 0 : i;
}

/// Api padam (abu-abu) bila belum ada streak ATAU hari baru sudah lewat 00.00
/// dan belum ada lagu yang diputar (atRisk). Begitu lagu diputar dan streak
/// terhitung, atRisk kembali false dan warna api kembali.
bool _isGray(StreakState s) => s.count == 0 || s.atRisk;

/// Kartu streak di beranda. Juga mendengarkan perubahan tingkat api untuk
/// memunculkan popup perayaan yang bisa dibagikan ke story.
class StreakCard extends StatefulWidget {
  const StreakCard({super.key});

  @override
  State<StreakCard> createState() => _StreakCardState();
}

class _StreakCardState extends State<StreakCard> with WidgetsBindingObserver {
  late int _lastTier = _tierIndex(StreakService.instance.state.value.tier);
  late int _lastCount = StreakService.instance.state.value.count;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    StreakService.instance.state.addListener(_onState);
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    StreakService.instance.state.removeListener(_onState);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {}); // cek ulang hari baru saat app dibuka lagi
      _scheduleMidnight();
    }
  }

  // Jam 00.00 WIB (UTC+7): bangun ulang kartu supaya api langsung abu-abu.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final next = DateTime.utc(wib.year, wib.month, wib.day + 1);
    final delay = next.difference(wib) + const Duration(seconds: 1);
    _midnight = Timer(delay, () {
      if (!mounted) return;
      setState(() {});
      _scheduleMidnight();
    });
  }

  void _onState() {
    final s = StreakService.instance.state.value;
    final idx = _tierIndex(s.tier);
    // _lastCount > 0 mencegah popup palsu saat data pertama kali dimuat.
    final levelUp = idx > _lastTier && _lastCount > 0 && !s.atRisk;
    _lastTier = idx;
    _lastCount = s.count;
    if (levelUp && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showStreakCelebration(context, s);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<StreakState>(
      valueListenable: StreakService.instance.state,
      builder: (context, s, _) {
        final tier = s.tier;
        final gray = _isGray(s);
        final sub = s.count == 0
            ? 'Dengarkan lagu untuk menyalakan api'
            : s.atRisk
                ? 'Api padam. Putar lagu untuk menyalakannya lagi'
                : tier.name;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: GestureDetector(
            // Tekan lama = pratinjau popup perayaan (untuk uji coba).
            onLongPress: () => showStreakCelebration(context, s),
            child: GlassCard(
              radius: 22,
              tint: gray ? _grayCols[0] : Color(tier.colors[1]),
              onTap: () => showFlameSheet(context),
              padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
              child: Row(
                children: [
                  FlameIcon(tier: tier, size: 62, lit: !gray),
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
                              style: TextStyle(
                                fontSize: 30,
                                height: 1.05,
                                fontWeight: FontWeight.w800,
                                color: gray ? Colors.white70 : Colors.white,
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


// ---------------------------------------------------------------------------
// Sheet "Gaya api": grid 2 kolom
// ---------------------------------------------------------------------------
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
    final curIdx = _tierIndex(s.tier);
    final gray = _isGray(s);
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, controller) => Container(
        decoration: BoxDecoration(
          color: Default_Theme.themeColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: CustomScrollView(
          controller: controller,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const Text('Gaya api',
                        style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(
                      'Dengarkan lagu ${StreakService.qualifySeconds} detik '
                      'tiap hari. Makin rajin, makin menyala apinya. '
                      'Rekor kamu ${s.best} hari.',
                      style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.7)),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.86,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _TierCard(
                    tier: kFlameTiers[i],
                    current: i == curIdx,
                    count: s.count,
                    gray: gray,
                  ),
                  childCount: kFlameTiers.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TierCard extends StatelessWidget {
  const _TierCard({
    required this.tier,
    required this.current,
    required this.count,
    required this.gray,
  });
  final FlameTier tier;
  final bool current;
  final int count;
  final bool gray;

  @override
  Widget build(BuildContext context) {
    final unlocked = count >= tier.minDays;
    final left = tier.minDays - count;
    final status = current
        ? 'Kamu di sini'
        : unlocked
            ? 'Terbuka'
            : '$left hari lagi';
    return Container(
      decoration: BoxDecoration(
        color: Default_Theme.surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: current
              ? Colors.white
              : Colors.white.withValues(alpha: 0.06),
          width: current ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Opacity(
            opacity: unlocked ? 1 : 0.55,
            child: FlameIcon(
              tier: tier,
              size: 92,
              lit: !(gray && unlocked),
              animate: current && !gray,
            ),
          ),
          const SizedBox(height: 8),
          Text(tier.name,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
          const SizedBox(height: 2),
          Text(tier.minDays == 0 ? 'mulai' : '${tier.minDays} hari',
              style: TextStyle(
                  fontSize: 14, color: Colors.white.withValues(alpha: 0.75))),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(unlocked ? Icons.check_rounded : Icons.lock_outline_rounded,
                  size: 15, color: Colors.white.withValues(alpha: 0.8)),
              const SizedBox(width: 4),
              Text(status,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.8))),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Popup perayaan + bagikan ke story (rasio 9:16)
// ---------------------------------------------------------------------------
Future<void> showStreakCelebration(BuildContext context, StreakState s) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: Colors.black.withValues(alpha: 0.78),
    transitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (ctx, _, __) => _CelebrationDialog(state: s),
    transitionBuilder: (ctx, anim, _, child) {
      final c = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(c), child: child),
      );
    },
  );
}

class _CelebrationDialog extends StatefulWidget {
  const _CelebrationDialog({required this.state});
  final StreakState state;

  @override
  State<_CelebrationDialog> createState() => _CelebrationDialogState();
}

class _CelebrationDialogState extends State<_CelebrationDialog> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final b = _key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final img = await b.toImage(pixelRatio: 1080 / b.size.width);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final f = File(
          '${Directory.systemTemp.path}/vynora_streak_${widget.state.count}.png');
      await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path, mimeType: 'image/png')],
          text: '${widget.state.count} hari berturut-turut dengerin musik di Vynora',
        ),
      );
    } catch (_) {
      messenger?.showSnackBar(
          const SnackBar(content: Text('Gagal membagikan gambar')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final tier = s.tier;
    final mq = MediaQuery.of(context);
    final maxH = mq.size.height - mq.padding.vertical - 150;
    final w = math.min(mq.size.width - 56, maxH * 9 / 16);
    final h = w * 16 / 9;
    final c0 = Color(tier.colors[0]);
    final c1 = Color(tier.colors[1]);
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: _key,
              child: Container(
                width: w,
                height: h,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(const Color(0xFF07080B), c0, 0.10)!,
                      Color.lerp(const Color(0xFF0B0C10), c1, 0.34)!,
                      Color.lerp(const Color(0xFF07080B), c0, 0.58)!,
                    ],
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: h * 0.07,
                      child: Text('VYNORA',
                          style: TextStyle(
                              fontSize: w * 0.045,
                              letterSpacing: w * 0.02,
                              fontWeight: FontWeight.w800,
                              color: Colors.white.withValues(alpha: 0.7))),
                    ),
                    Positioned(
                      top: h * 0.15,
                      child: FlameIcon(tier: tier, size: w * 0.72),
                    ),
                    Positioned(
                      top: h * 0.54,
                      child: Text('${s.count}',
                          style: TextStyle(
                              fontSize: w * 0.30,
                              height: 1,
                              fontWeight: FontWeight.w900,
                              color: Colors.white)),
                    ),
                    Positioned(
                      top: h * 0.54 + w * 0.32,
                      child: Text('hari berturut-turut',
                          style: TextStyle(
                              fontSize: w * 0.065,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.9))),
                    ),
                    Positioned(
                      bottom: h * 0.07,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: w * 0.06, vertical: w * 0.025),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25)),
                        ),
                        child: Text('Api ${tier.name} terbuka',
                            style: TextStyle(
                                fontSize: w * 0.05,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: Icon(Icons.ios_share_rounded, size: 20),
                  label: Text(_busy ? 'Menyiapkan...' : 'Bagikan ke Story'),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Api "Pijar": lidah api berlapis yang meliuk, bara naik, cahaya menyebar.
// Makin tinggi tingkat, makin banyak lidah api. Abu-abu saat padam.
// ---------------------------------------------------------------------------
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
    duration: const Duration(milliseconds: 2200),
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
              level: _tierIndex(widget.tier),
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
  _FlamePainter({
    required this.tier,
    required this.level,
    required this.t,
    required this.lit,
  });
  final FlameTier tier;
  final int level;
  final double t;
  final bool lit;

  // dx, lebar, tinggi, fase, miring (semua relatif terhadap ukuran)
  static const _tg = <(double, double, double, double, double)>[
    (0.0, .46, .84, 0.0, 0.0),
    (-.20, .30, .55, 1.3, -.07),
    (.20, .30, .50, 2.4, .07),
    (-.31, .20, .34, 3.1, -.10),
    (.31, .20, .32, 4.2, .10),
  ];

  Path _tongue(double cx, double by, double w, double h, double lean, double wob) {
    final tx = cx + lean;
    final ty = by - h;
    return Path()
      ..moveTo(cx - w / 2, by)
      ..cubicTo(cx - w * .62, by - h * .34, cx - w * .14 + wob, by - h * .64, tx, ty)
      ..cubicTo(cx + w * .22 + wob, by - h * .58, cx + w * .62, by - h * .32, cx + w / 2, by)
      ..quadraticBezierTo(cx, by + w * .30, cx - w / 2, by)
      ..close();
  }

  List<Color> _colors() {
    if (!lit) return _grayCols;
    if (tier.minDays >= 200) {
      Color hue(double o) =>
          HSVColor.fromAHSV(1, ((t + o) % 1.0) * 360, 0.8, 1).toColor();
      return [hue(0), hue(.33), hue(.66)];
    }
    return [for (final c in tier.colors) Color(c)];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cols = _colors();
    final ph = lit ? t * 2 * math.pi : 0.0;
    final by = s * .90;
    final n = level >= 3 ? 5 : (level >= 1 ? 3 : 1);
    final boost = level >= 5 ? 1.08 : 1.0;

    if (lit) {
      final center = Offset(s * .5, s * .58);
      canvas.drawCircle(
        center,
        s * .5,
        Paint()
          ..shader = RadialGradient(colors: [
            cols[1].withValues(alpha: .42 + .06 * math.sin(ph * 2)),
            cols[1].withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: center, radius: s * .5)),
      );
    }

    final area = Rect.fromLTWH(0, s * .05, s, by - s * .05);
    Shader grad(Color a, Color b) => LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [a, b],
        ).createShader(area);

    // Lapis: 0 luar, 1 tengah, 2 inti.
    for (var layer = 0; layer < 3; layer++) {
      final k = const [1.0, .68, .36][layer];
      final paint = Paint()
        ..shader = layer == 0
            ? grad(cols[0], cols[1])
            : layer == 1
                ? grad(cols[1], cols[2])
                : grad(cols[2], Colors.white);
      final order = layer == 2 ? [0] : [for (var i = n - 1; i >= 0; i--) i];
      for (final i in order) {
        final g = _tg[i];
        final off = g.$4;
        final lean = g.$5 * s + math.sin(ph + off) * s * .035 * (i == 0 ? 1 : 1.4);
        final wob = math.sin(ph * 2 + off) * s * .03;
        final flick = 1 + math.sin(ph * 3 + off) * (lit ? .045 : 0);
        canvas.drawPath(
          _tongue(
            s * (.5 + g.$1 * k.clamp(.5, 1.0)),
            by - (layer == 0 ? 0 : s * .012 * layer),
            s * g.$2 * k,
            s * g.$3 * k * flick * boost,
            lean * k,
            wob * k,
          ),
          paint,
        );
      }
    }

    if (lit) {
      final count = 3 + level;
      final p = Paint()..color = cols[2];
      for (var i = 0; i < count; i++) {
        final life = (t + i / count) % 1.0;
        final x = s * (.5 + .24 * math.sin(i * 2.4 + life * 5));
        final y = by - life * s * .98;
        p.color = cols[2].withValues(alpha: (1 - life) * .9);
        canvas.drawCircle(Offset(x, y), s * (.016 + .012 * (1 - life)), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FlamePainter old) =>
      old.t != t || old.tier != tier || old.lit != lit || old.level != level;
}
