import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:streambeats/screens/screen/ambient/ambient_kit.dart';

/// Layar Malam: jam minimalis redup di latar hitam pekat, hemat daya.
class NightScreen extends StatefulWidget {
  const NightScreen({super.key});
  @override
  State<NightScreen> createState() => _NightScreenState();
}

class _NightScreenState extends State<NightScreen> with ImmersiveScreenMixin {
  final _s = AmbientSettings.instance;
  bool _controls = false;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    enterImmersive();
    _s.load();
    _s.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _s.removeListener(_refresh);
    leaveImmersive();
    super.dispose();
  }

  void _toggle() {
    final t = ++_token;
    setState(() => _controls = !_controls);
    if (_controls) {
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted && t == _token) setState(() => _controls = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = nightColors.values.elementAt(_s.nightColor);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: TickingClock(
                perSecond: false,
                builder: (_, now) {
                  // Geser kecil tiap menit agar piksel tidak terbakar (burn-in).
                  final shift = Offset(
                      ((now.minute % 5) - 2) * 6.0, ((now.minute % 3) - 1) * 8.0);
                  return Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 900),
                      child: Transform.translate(
                        key: ValueKey(now.minute),
                        offset: shift,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(timeLabel(now, h24: _s.night24),
                                    style: TextStyle(
                                        color: color,
                                        fontSize: 96,
                                        height: 1,
                                        fontWeight: FontWeight.w400,
                                        letterSpacing: -2,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                        decoration: TextDecoration.none)),
                                if (!_s.night24)
                                  Text(now.hour < 12 ? 'AM' : 'PM',
                                      style: TextStyle(
                                          color: color.withValues(alpha: 0.7),
                                          fontSize: 18,
                                          decoration: TextDecoration.none)),
                                if (_s.nightShowDate) ...[
                                  const SizedBox(height: 14),
                                  Text(dateLabel(now),
                                      style: TextStyle(
                                          color: color.withValues(alpha: 0.7),
                                          fontSize: 17,
                                          decoration: TextDecoration.none)),
                                ],
                                if (_s.nightShowExtra) ...[
                                  const SizedBox(height: 14),
                                  BatteryInfo(
                                      color: color.withValues(alpha: 0.65),
                                      size: 14),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            IgnorePointer(
              child: ColoredBox(
                  color: Colors.black.withValues(
                      alpha: (1 - _s.nightBrightness).clamp(0.0, 0.95))),
            ),
            AnimatedOpacity(
              opacity: _controls ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              child: IgnorePointer(
                ignoring: !_controls,
                child: SafeArea(
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: IconButton(
                            tooltip: 'Keluar dari Layar Malam',
                            onPressed: () => Navigator.of(context).maybePop(),
                            style: IconButton.styleFrom(
                                fixedSize: const Size.square(48),
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.1)),
                            icon: Icon(Icons.close_rounded,
                                color: color.withValues(alpha: 0.9)),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
                        child: Row(
                          children: [
                            Icon(Icons.brightness_low_rounded,
                                color: color.withValues(alpha: 0.8)),
                            Expanded(
                              child: Slider(
                                value: _s.nightBrightness.clamp(0.03, 0.8),
                                min: 0.03,
                                max: 0.8,
                                activeColor: color,
                                onChanged: (v) {
                                  _s.nightBrightness = v;
                                  _s.refresh();
                                },
                                onChangeEnd: (_) => _s.save(),
                              ),
                            ),
                            Icon(Icons.brightness_high_rounded,
                                color: color.withValues(alpha: 0.8)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
