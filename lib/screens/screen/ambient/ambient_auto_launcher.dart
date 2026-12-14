import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/material.dart';
import 'package:streambeats/screens/screen/ambient/ambient_kit.dart';
import 'package:streambeats/screens/screen/ambient/ambient_screen.dart';
import 'package:streambeats/screens/screen/ambient/night_screen.dart';

/// Membuka Ambient Mode saat dicas dan Layar Malam sesuai jadwal.
/// Hanya aktif saat aplikasi di depan, dan tidak membuka ulang setelah pengguna keluar.
class AmbientAutoLauncher extends StatefulWidget {
  final Widget child;
  final NavigatorState? Function() navigator;
  const AmbientAutoLauncher(
      {super.key, required this.child, required this.navigator});
  @override
  State<AmbientAutoLauncher> createState() => _AmbientAutoLauncherState();
}

class _AmbientAutoLauncherState extends State<AmbientAutoLauncher>
    with WidgetsBindingObserver {
  final _s = AmbientSettings.instance;
  final _battery = Battery();
  StreamSubscription<BatteryState>? _sub;
  Timer? _timer;
  bool _foreground = true;
  bool _charging = false;
  bool _ambientDismissed = false;
  bool _nightDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _s.load();
    _sub = _battery.onBatteryStateChanged.listen((st) {
      _charging = st == BatteryState.charging || st == BatteryState.full;
      if (!_charging) _ambientDismissed = false;
      _evaluate();
    }, onError: (_) {});
    _battery.batteryState.then((st) {
      _charging = st == BatteryState.charging || st == BatteryState.full;
    }).catchError((_) {});
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _evaluate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) _evaluate();
  }

  Future<void> _open(Widget page, {required bool night}) async {
    final nav = widget.navigator();
    if (nav == null) return;
    await nav.push(ambientRoute(page));
    // Pengguna keluar sendiri: jangan buka lagi sampai kondisi berakhir.
    if (night) {
      _nightDismissed = true;
    } else {
      _ambientDismissed = true;
    }
  }

  void _evaluate() {
    if (!mounted || !_foreground || !_s.loaded) return;
    final inNight = _s.inNightWindow(DateTime.now());
    if (!inNight) _nightDismissed = false;
    if (AmbientRuntime.active.value) return;
    if (inNight && !_nightDismissed) {
      _open(const NightScreen(), night: true);
    } else if (_s.ambientAuto && _charging && !_ambientDismissed && !inNight) {
      _open(const AmbientScreen(), night: false);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
