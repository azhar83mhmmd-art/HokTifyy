import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:streambeats/screens/screen/ambient/ambient_kit.dart';
import 'package:streambeats/screens/screen/ambient/ambient_now_playing.dart';

/// Ambient Mode: jam layar penuh dengan aurora lembut bergaya kaca.
class AmbientScreen extends StatefulWidget {
  const AmbientScreen({super.key});
  @override
  State<AmbientScreen> createState() => _AmbientScreenState();
}

class _AmbientScreenState extends State<AmbientScreen>
    with SingleTickerProviderStateMixin, ImmersiveScreenMixin {
  final _s = AmbientSettings.instance;
  late final AnimationController _drift = AnimationController(
      vsync: this, duration: const Duration(seconds: 40));
  bool _controls = false;
  int _controlsToken = 0;

  @override
  void initState() {
    super.initState();
    enterImmersive();
    _s.load();
    _s.addListener(_onSettings);
    _applyAnim();
  }

  void _onSettings() {
    _applyAnim();
    if (mounted) setState(() {});
  }

  void _applyAnim() {
    if (_s.ambientAnim) {
      if (!_drift.isAnimating) _drift.repeat();
    } else {
      _drift.stop();
    }
  }

  @override
  void dispose() {
    _s.removeListener(_onSettings);
    _drift.dispose();
    leaveImmersive();
    super.dispose();
  }

  void _toggleControls() {
    final token = ++_controlsToken;
    setState(() => _controls = !_controls);
    if (_controls) {
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted && token == _controlsToken) setState(() => _controls = false);
      });
    }
  }

  void _poke() {
    final token = ++_controlsToken;
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && token == _controlsToken) setState(() => _controls = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ambientThemes[_s.theme];
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _drift,
                builder: (_, __) =>
                    CustomPaint(painter: _AuroraPainter(_drift.value, theme)),
              ),
            ),
            SafeArea(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: _glassPanel(theme),
                  ),
                ),
              ),
            ),
            // Redupkan layar (hemat baterai di layar OLED).
            IgnorePointer(
              child: ColoredBox(
                  color: Colors.black
                      .withValues(alpha: (1 - _s.ambientBrightness).clamp(0.0, 0.92))),
            ),
            AnimatedOpacity(
              opacity: _controls ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: IgnorePointer(ignoring: !_controls, child: _controlsBar(theme)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glassPanel(AmbientTheme theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 34),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(48),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.13),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TickingClock(
            perSecond: _s.showSeconds,
            builder: (_, now) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                buildClockFace(
                    style: _s.clockStyle,
                    now: now,
                    theme: theme,
                    h24: true,
                    seconds: _s.showSeconds),
                const SizedBox(height: 14),
                Text(dateLabel(now),
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 20,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.none)),
              ],
            ),
          ),
          if (_s.showBattery) ...[
            const SizedBox(height: 18),
            BatteryInfo(color: Colors.white.withValues(alpha: 0.9), size: 16),
          ],
          if (_s.showSong) ...[
            const SizedBox(height: 20),
            const AmbientNowPlaying(),
          ],
        ],
      ),
    );
  }

  Widget _controlsBar(AmbientTheme theme) => SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  _roundBtn(Icons.close_rounded, 'Keluar', () => Navigator.of(context).maybePop()),
                  const Spacer(),
                  _roundBtn(Icons.access_time_rounded, 'Ganti gaya jam', () {
                    _s.clockStyle = (_s.clockStyle + 1) % clockStyleNames.length;
                    _s.save();
                    _poke();
                  }),
                  const SizedBox(width: 10),
                  _roundBtn(Icons.palette_outlined, 'Ganti warna', () {
                    _s.theme = (_s.theme + 1) % ambientThemes.length;
                    _s.save();
                    _poke();
                  }),
                ],
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 20),
              child: Row(
                children: [
                  const Icon(Icons.brightness_low_rounded, color: Colors.white70),
                  Expanded(
                    child: Slider(
                      value: _s.ambientBrightness.clamp(0.1, 1.0),
                      min: 0.1,
                      max: 1.0,
                      activeColor: theme.a,
                      onChanged: (v) {
                        _s.ambientBrightness = v;
                        _s.refresh();
                        _poke();
                      },
                      onChangeEnd: (_) => _s.save(),
                    ),
                  ),
                  const Icon(Icons.brightness_high_rounded, color: Colors.white70),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _roundBtn(IconData i, String tip, VoidCallback onTap) => IconButton(
        tooltip: tip,
        onPressed: onTap,
        style: IconButton.styleFrom(
            fixedSize: const Size.square(48),
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.22))),
        icon: Icon(i, color: Colors.white),
      );
}

/// Aurora: tiga gradien radial yang melayang pelan (tanpa blur mahal).
class _AuroraPainter extends CustomPainter {
  final double t;
  final AmbientTheme theme;
  _AuroraPainter(this.t, this.theme);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF05060A));
    final a = t * 2 * math.pi;
    void blob(Offset p, double r, Color c) {
      final rect = Rect.fromCircle(center: p, radius: r);
      canvas.drawCircle(
          p,
          r,
          Paint()
            ..shader = RadialGradient(
                    colors: [c.withValues(alpha: 0.34), c.withValues(alpha: 0)])
                .createShader(rect));
    }

    final w = size.width, h = size.height;
    blob(Offset(w * (0.25 + 0.12 * math.sin(a)), h * (0.25 + 0.08 * math.cos(a))),
        w * 0.75, theme.a);
    blob(Offset(w * (0.8 + 0.1 * math.cos(a)), h * (0.7 + 0.1 * math.sin(a))),
        w * 0.8, theme.b);
    blob(Offset(w * (0.5 + 0.15 * math.sin(a + 2)), h * (0.95 + 0.05 * math.cos(a))),
        w * 0.6, theme.a);
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter old) =>
      old.t != t || old.theme != theme;
}
