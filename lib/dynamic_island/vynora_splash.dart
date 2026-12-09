import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Animasi pembuka Vynora (logo kaca + tulisan "VYNORA MUSIC", ±3,6 detik).
///
/// Dipakai sebagai pembungkus halaman awal:
///   home: VynoraSplash(child: HalamanAwalMu())
///
/// Animasi berasal dari assets/vynora_intro.webp (WebP beranimasi dengan alfa),
/// jadi tidak butuh paket tambahan seperti video_player.
class VynoraSplash extends StatefulWidget {
  const VynoraSplash({
    super.key,
    required this.child,
    this.asset = 'assets/vynora_intro.webp',
    this.duration = const Duration(milliseconds: 3700),
    this.enabled = true,
  });

  final Widget child;
  final String asset;

  /// Lama animasi sebelum masuk ke aplikasi.
  final Duration duration;

  /// Isi false untuk melewati intro (mis. saat debug).
  final bool enabled;

  @override
  State<VynoraSplash> createState() => _VynoraSplashState();
}

class _VynoraSplashState extends State<VynoraSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow;
  Timer? _timer;
  bool _done = false;
  bool _started = false;
  bool _canSkip = false;

  @override
  void initState() {
    super.initState();
    _done = !widget.enabled;
    _glow = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _glow.dispose();
    super.dispose();
  }

  /// Dipanggil saat frame pertama WebP sudah tampil: baru mulai menghitung.
  void _onFirstFrame() {
    if (_started) return;
    _started = true;
    _glow.forward();
    _timer = Timer(widget.duration, _finish);
    Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _canSkip = true);
    });
  }

  void _finish() {
    if (!mounted || _done) return;
    setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 520),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _done
          ? KeyedSubtree(
              key: const ValueKey<String>('app'),
              child: widget.child,
            )
          : KeyedSubtree(
              key: const ValueKey<String>('splash'),
              child: _splash(context),
            ),
    );
  }

  Widget _splash(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final w = math.min(size.width * 0.62, 340.0);
    final h = w * 440 / 360;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _canSkip ? _finish : null,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFF040708),
                Color(0xFF060B0C),
                Color(0xFF05070D),
              ],
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              // cahaya lembut di belakang logo, mekar mengikuti tempo animasi
              AnimatedBuilder(
                animation: _glow,
                builder: (context, _) {
                  final t = _glow.value;
                  final k = math.sin(t * math.pi).clamp(0.0, 1.0).toDouble();
                  final r = w * (1.1 + 0.5 * k);
                  return Container(
                    width: r * 2,
                    height: r * 2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          Color.fromARGB((0x3C * k).round(), 0x8F, 0xE8, 0xFF),
                          Color.fromARGB((0x1E * k).round(), 0xB6, 0x9C, 0xFF),
                          const Color(0x00000000),
                        ],
                        stops: const <double>[0.0, 0.45, 1.0],
                      ),
                    ),
                  );
                },
              ),
              SizedBox(
                width: w,
                height: h,
                child: Image.asset(
                  widget.asset,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  frameBuilder: (context, child, frame, sync) {
                    if (frame != null || sync) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _onFirstFrame();
                      });
                    }
                    return child;
                  },
                  errorBuilder: (context, error, stack) {
                    // Aset belum terdaftar di pubspec.yaml: lewati intro, jangan macet.
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _finish(),
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
