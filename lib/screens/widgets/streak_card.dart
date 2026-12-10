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
import 'package:streambeats/screens/widgets/story_studio.dart';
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
              tint: Colors.white,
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
                        if (_tierIndex(tier) + 1 < kFlameTiers.length) ...[
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: LinearProgressIndicator(
                              minHeight: 5,
                              value: (s.count /
                                      kFlameTiers[_tierIndex(tier) + 1].minDays)
                                  .clamp(0.0, 1.0),
                              color: gray ? _grayCols[2] : Color(tier.colors[1]),
                              backgroundColor: Colors.white12,
                            ),
                          ),
                        ],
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
    useRootNavigator: true,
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
      builder: (context, controller) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
        decoration: BoxDecoration(
          color: const Color(0xB31B1C21),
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
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => openStoryStudio(context),
                        child: const Text('Buat Story'),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 140),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.84,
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
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: current
              ? Colors.white
              : Colors.white.withValues(alpha: 0.06),
          width: current ? 2 : 1,
        ),
      ),
      padding: const EdgeInsets.all(8),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
        mainAxisSize: MainAxisSize.min,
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
  _FlamePainter({required this.tier, required this.level, required this.t, required this.lit});
  final FlameTier tier;
  final int level;
  final double t;
  final bool lit;

  /// Bentuk lidah api dalam koordinat 0..1; ujungnya meliuk mengikuti [ph].
  Path _shape(int style, double s, double ph) {
    Offset o(double x, double y) =>
        Offset((x + math.sin(ph + y * 5) * .03 * (1 - y)) * s, y * s);
    final p = Path()..moveTo(o(.5, .91).dx, o(.5, .91).dy);
    void c(double a, double b, double d, double e, double x, double y) {
      final u = o(a, b), v = o(d, e), w = o(x, y);
      p.cubicTo(u.dx, u.dy, v.dx, v.dy, w.dx, w.dy);
    }

    c(.29, .91, .17, .81, .17, .66);
    if (style == 0) {
      c(.17, .47, .52, .36, .45, .08);
      c(.67, .24, .83, .45, .83, .66);
    } else if (style == 1) {
      c(.17, .47, .49, .39, .43, .08);
      c(.63, .17, .57, .33, .66, .44);
      c(.71, .42, .73, .37, .72, .30);
      c(.80, .43, .83, .55, .83, .66);
    } else {
      c(.17, .52, .24, .45, .30, .35);
      c(.29, .47, .34, .52, .40, .49);
      c(.51, .38, .37, .25, .43, .05);
      c(.65, .17, .54, .34, .66, .45);
      c(.73, .43, .75, .36, .73, .27);
      c(.85, .42, .83, .54, .83, .66);
    }
    c(.83, .81, .71, .91, .5, .91);
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cols = lit ? [for (final c in tier.colors) Color(c)] : _grayCols;
    final ph = lit ? t * 2 * math.pi : 0.0;
    final style = level <= 1 ? 0 : (level <= 2 ? 1 : 2);
    final center = Offset(s * .5, s * .6);
    final bounds = Offset.zero & size;

    if (lit) {
      canvas.drawCircle(
        center,
        s * .5,
        Paint()
          ..shader = RadialGradient(colors: [
            cols[1].withValues(alpha: .50 + .08 * math.sin(ph * 2)),
            cols[1].withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: center, radius: s * .5)),
      );
      if (tier.minDays >= 100) {
        final ray = Paint()
          ..color = cols[2].withValues(alpha: .35)
          ..strokeWidth = s * .018
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 12; i++) {
          final d = Offset.fromDirection(i * math.pi / 6 + t * math.pi / 6);
          canvas.drawLine(center + d * s * .39, center + d * s * .47, ray);
        }
      }
    }

    canvas.drawOval(
      Rect.fromCenter(center: Offset(s * .5, s * .93), width: s * .8, height: s * .07),
      Paint()
        ..color = cols[1].withValues(alpha: .35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .025),
    );

    Paint fill(List<Color> c) => Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(
              begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: c)
          .createShader(bounds);

    void layer(Path path, double k, Paint paint) {
      canvas.save();
      canvas.translate(s * .5 * (1 - k), s * .89 * (1 - k));
      canvas.scale(k);
      canvas.drawPath(path, paint);
      canvas.restore();
    }

    final outer = _shape(style, s, ph);
    canvas.drawPath(outer, fill([cols[0], Color.lerp(cols[0], cols[1], .55)!]));
    layer(outer, .84, fill([cols[1], Color.lerp(cols[1], cols[2], .35)!]));
    layer(_shape(0, s, ph + 1.6), .56, fill([Colors.white, cols[2]]));
    layer(_shape(0, s, ph + 3.1), .30, Paint()
      ..color = Colors.white.withValues(alpha: lit ? .95 : .55)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .02));
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .014
        ..color = Colors.white.withValues(alpha: .22),
    );

    if (lit) {
      final n = 4 + level;
      for (var i = 0; i < n; i++) {
        final life = (t + i / n) % 1.0;
        final x = s * (.5 + .34 * math.sin(i * 2.4 + life * 3));
        canvas.drawCircle(
          Offset(x, s * (.75 - life * .72)),
          s * (.008 + .014 * (1 - life)),
          Paint()..color = cols[2].withValues(alpha: math.sin(life * math.pi)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FlamePainter old) =>
      old.t != t || old.tier != tier || old.lit != lit || old.level != level;
}
