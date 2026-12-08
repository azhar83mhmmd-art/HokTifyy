import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:streambeats/utils/load_image.dart';

/// Latar "liquid" dari sampul lagu, mengikuti cara kerja LiquidBackground
/// Metrolist: tiga salinan sampul diperbesar, berputar lambat pada periode
/// berbeda (130 dtk, 90 dtk, 70 dtk), diburamkan sekaligus, lalu diberi
/// lapisan gelap (scrim) agar teks tetap terbaca.
///
/// Blur dikenakan SEKALI pada seluruh tumpukan dan putaran diperbarui sekitar
/// 15 fps (Metrolist juga membatasi interval frame dekoratif), jadi ringan.
class LiquidArtBackground extends StatefulWidget {
  const LiquidArtBackground({
    super.key,
    required this.artUrl,
    this.animate = true,
  });

  final String artUrl;
  final bool animate;

  @override
  State<LiquidArtBackground> createState() => _LiquidArtBackgroundState();
}

class _LiquidArtBackgroundState extends State<LiquidArtBackground> {
  static double _globalSeconds = 0; // lanjut dari posisi terakhir antar lagu
  Timer? _timer;
  final Stopwatch _clock = Stopwatch();
  double _origin = 0;
  double _seconds = _globalSeconds;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant LiquidArtBackground old) {
    super.didUpdateWidget(old);
    if (old.animate != widget.animate) _syncTimer();
  }

  void _syncTimer() {
    _timer?.cancel();
    _clock.stop();
    if (!widget.animate) return;
    _origin = _seconds;
    _clock
      ..reset()
      ..start();
    _timer = Timer.periodic(const Duration(milliseconds: 66), (_) {
      if (!mounted) return;
      setState(() {
        _seconds = _origin + _clock.elapsedMilliseconds / 1000.0;
        _globalSeconds = _seconds;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  double _deg(double period, {bool reverse = false}) {
    final d = 360.0 * ((_seconds % period) / period);
    return (reverse ? -d : d) * math.pi / 180.0;
  }

  Widget _layer(double scale, double angle, Alignment shift, double opacity) {
    return Opacity(
      opacity: opacity,
      child: Transform.rotate(
        angle: angle,
        alignment: shift,
        child: Transform.scale(
          scale: scale,
          child: LoadImageCached(
            imageUrl: widget.artUrl,
            fallbackUrl: widget.artUrl,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 38, sigmaY: 38),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _layer(2.4, _deg(130, reverse: true), Alignment.center, 1.0),
                  _layer(1.9, _deg(90), const Alignment(0.35, -0.25), 0.62),
                  _layer(1.5, _deg(70), const Alignment(-0.3, 0.3), 0.45),
                ],
              ),
            ),
          ),
          // Scrim: hitam 50% + putih tipis, seperti Metrolist.
          const ColoredBox(color: Color(0x80000000)),
          const ColoredBox(color: Color(0x0DFFFFFF)),
        ],
      ),
    );
  }
}
