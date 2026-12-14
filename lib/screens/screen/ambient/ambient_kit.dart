import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Penanda global: true selama Ambient Mode / Layar Malam sedang tampil.
class AmbientRuntime {
  static final ValueNotifier<bool> active = ValueNotifier(false);
}

class AmbientTheme {
  final String name;
  final Color a;
  final Color b;
  const AmbientTheme(this.name, this.a, this.b);
}

const ambientThemes = <AmbientTheme>[
  AmbientTheme('Violet', Color(0xFF7C5CFF), Color(0xFF2DD4BF)),
  AmbientTheme('Senja', Color(0xFFFF8A5C), Color(0xFFFF4D8D)),
  AmbientTheme('Samudra', Color(0xFF38BDF8), Color(0xFF6366F1)),
  AmbientTheme('Hutan', Color(0xFF34D399), Color(0xFFA3E635)),
  AmbientTheme('Monokrom', Color(0xFFFFFFFF), Color(0xFF9CA3AF)),
];

const nightColors = <String, Color>{
  'Merah': Color(0xFFFF5A4D),
  'Amber': Color(0xFFFFB04D),
  'Hijau': Color(0xFF6EE7A0),
  'Putih': Color(0xFFE6E6E6),
};

const clockStyleNames = ['Besar', 'Bertumpuk', 'Analog'];

/// Pengaturan Ambient Mode dan Layar Malam (disimpan di SharedPreferences).
class AmbientSettings extends ChangeNotifier {
  AmbientSettings._();
  static final AmbientSettings instance = AmbientSettings._();

  bool loaded = false;

  /// Memberi tahu pendengar (mis. saat slider digeser) tanpa menyimpan.
  void refresh() => notifyListeners();

  // Ambient Mode
  bool ambientAuto = false; // otomatis saat dicas
  int clockStyle = 0;
  int theme = 0;
  double ambientBrightness = 0.8;
  bool ambientAnim = true;
  bool showBattery = true;
  bool showSeconds = false;
  bool showSong = true;

  // Layar Malam
  int nightColor = 0; // indeks nightColors
  double nightBrightness = 0.2;
  bool night24 = true;
  bool nightShowDate = true;
  bool nightShowExtra = true;
  bool nightSchedule = false;
  int nightStartMin = 22 * 60;
  int nightEndMin = 5 * 60;

  Future<void> load() async {
    if (loaded) return;
    final p = await SharedPreferences.getInstance();
    ambientAuto = p.getBool('amb.auto') ?? ambientAuto;
    clockStyle = (p.getInt('amb.style') ?? clockStyle).clamp(0, 2);
    theme = (p.getInt('amb.theme') ?? theme).clamp(0, ambientThemes.length - 1);
    ambientBrightness = p.getDouble('amb.bright') ?? ambientBrightness;
    ambientAnim = p.getBool('amb.anim') ?? ambientAnim;
    showBattery = p.getBool('amb.battery') ?? showBattery;
    showSeconds = p.getBool('amb.seconds') ?? showSeconds;
    showSong = p.getBool('amb.song') ?? showSong;
    nightColor =
        (p.getInt('night.color') ?? nightColor).clamp(0, nightColors.length - 1);
    nightBrightness = p.getDouble('night.bright') ?? nightBrightness;
    night24 = p.getBool('night.24h') ?? night24;
    nightShowDate = p.getBool('night.date') ?? nightShowDate;
    nightShowExtra = p.getBool('night.extra') ?? nightShowExtra;
    nightSchedule = p.getBool('night.sched') ?? nightSchedule;
    nightStartMin = p.getInt('night.start') ?? nightStartMin;
    nightEndMin = p.getInt('night.end') ?? nightEndMin;
    loaded = true;
    notifyListeners();
  }

  Future<void> save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('amb.auto', ambientAuto);
    await p.setInt('amb.style', clockStyle);
    await p.setInt('amb.theme', theme);
    await p.setDouble('amb.bright', ambientBrightness);
    await p.setBool('amb.anim', ambientAnim);
    await p.setBool('amb.battery', showBattery);
    await p.setBool('amb.seconds', showSeconds);
    await p.setBool('amb.song', showSong);
    await p.setInt('night.color', nightColor);
    await p.setDouble('night.bright', nightBrightness);
    await p.setBool('night.24h', night24);
    await p.setBool('night.date', nightShowDate);
    await p.setBool('night.extra', nightShowExtra);
    await p.setBool('night.sched', nightSchedule);
    await p.setInt('night.start', nightStartMin);
    await p.setInt('night.end', nightEndMin);
  }

  /// True bila [now] ada di dalam jadwal Layar Malam (boleh melewati tengah malam).
  bool inNightWindow(DateTime now) {
    if (!nightSchedule) return false;
    final m = now.hour * 60 + now.minute;
    if (nightStartMin == nightEndMin) return false;
    return nightStartMin < nightEndMin
        ? (m >= nightStartMin && m < nightEndMin)
        : (m >= nightStartMin || m < nightEndMin);
  }
}

const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _bulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus',
  'September', 'Oktober', 'November', 'Desember'
];

String dateLabel(DateTime d) =>
    '${_hari[d.weekday - 1]}, ${d.day} ${_bulan[d.month - 1]} ${d.year}';

String two(int v) => v.toString().padLeft(2, '0');

String timeLabel(DateTime d, {required bool h24, bool seconds = false}) {
  var h = d.hour;
  if (!h24) {
    h = h % 12;
    if (h == 0) h = 12;
  }
  final hh = h24 ? two(h) : '$h';
  return seconds ? '$hh:${two(d.minute)}:${two(d.second)}' : '$hh:${two(d.minute)}';
}

String timeMinLabel(int minutes) => '${two(minutes ~/ 60)}:${two(minutes % 60)}';

/// Mode layar penuh: sembunyikan system bar + jaga layar tetap menyala.
mixin ImmersiveScreenMixin<T extends StatefulWidget> on State<T> {
  void enterImmersive() {
    AmbientRuntime.active.value = true;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WakelockPlus.enable();
  }

  void leaveImmersive() {
    AmbientRuntime.active.value = false;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    WakelockPlus.disable();
  }
}

/// Jam yang berdetak hemat: tiap detik bila detik tampil, selain itu tiap menit.
class TickingClock extends StatefulWidget {
  final bool perSecond;
  final Widget Function(BuildContext, DateTime) builder;
  const TickingClock({super.key, required this.perSecond, required this.builder});
  @override
  State<TickingClock> createState() => _TickingClockState();
}

class _TickingClockState extends State<TickingClock> {
  late DateTime _now = DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant TickingClock old) {
    super.didUpdateWidget(old);
    if (old.perSecond != widget.perSecond) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final now = DateTime.now();
    final wait = widget.perSecond
        ? Duration(milliseconds: 1000 - now.millisecond)
        : Duration(seconds: 60 - now.second, milliseconds: -now.millisecond);
    _timer = Timer(wait, () {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      _schedule();
    });
    _now = now;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

/// Level baterai + status mengisi daya, diperbarui lewat event (tanpa polling).
class BatteryInfo extends StatefulWidget {
  final Color color;
  final double size;
  const BatteryInfo({super.key, required this.color, this.size = 15});
  @override
  State<BatteryInfo> createState() => _BatteryInfoState();
}

class _BatteryInfoState extends State<BatteryInfo> {
  final _battery = Battery();
  StreamSubscription<BatteryState>? _sub;
  int _level = -1;
  BatteryState _state = BatteryState.unknown;

  @override
  void initState() {
    super.initState();
    _refresh();
    _sub = _battery.onBatteryStateChanged.listen((s) {
      _state = s;
      _refresh();
    }, onError: (_) {});
  }

  Future<void> _refresh() async {
    try {
      final l = await _battery.batteryLevel;
      if (mounted) setState(() => _level = l);
    } catch (_) {}
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_level < 0) return const SizedBox.shrink();
    final charging =
        _state == BatteryState.charging || _state == BatteryState.full;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(charging ? Icons.battery_charging_full_rounded : Icons.battery_std_rounded,
            size: widget.size + 3, color: widget.color),
        const SizedBox(width: 5),
        Text('$_level%',
            style: TextStyle(
                color: widget.color,
                fontSize: widget.size,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.none)),
        if (charging) ...[
          const SizedBox(width: 8),
          Text('Mengisi daya',
              style: TextStyle(
                  color: widget.color.withValues(alpha: 0.7),
                  fontSize: widget.size - 1,
                  decoration: TextDecoration.none)),
        ],
      ],
    );
  }
}

/// Tiga gaya jam untuk Ambient Mode.
Widget buildClockFace({
  required int style,
  required DateTime now,
  required AmbientTheme theme,
  required bool h24,
  required bool seconds,
}) {
  const fig = [FontFeature.tabularFigures()];
  switch (style) {
    case 1:
      final hh = h24 ? two(now.hour) : two(now.hour % 12 == 0 ? 12 : now.hour % 12);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(hh,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 150,
                  height: 0.95,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -4,
                  fontFeatures: fig,
                  decoration: TextDecoration.none)),
          Text(two(now.minute),
              style: TextStyle(
                  color: theme.a,
                  fontSize: 150,
                  height: 0.95,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -4,
                  fontFeatures: fig,
                  decoration: TextDecoration.none)),
        ],
      );
    case 2:
      return SizedBox(
        width: 280,
        height: 280,
        child: CustomPaint(
            painter: _AnalogPainter(now: now, theme: theme, seconds: seconds)),
      );
    default:
      return Text(timeLabel(now, h24: h24, seconds: seconds),
          style: const TextStyle(
              color: Colors.white,
              fontSize: 104,
              height: 1,
              fontWeight: FontWeight.w500,
              letterSpacing: -3,
              fontFeatures: fig,
              decoration: TextDecoration.none));
  }
}

class _AnalogPainter extends CustomPainter {
  final DateTime now;
  final AmbientTheme theme;
  final bool seconds;
  _AnalogPainter({required this.now, required this.theme, required this.seconds});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final tick = Paint()
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.35);
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30;
      final major = i % 5 == 0;
      tick.strokeWidth = major ? 3 : 1.2;
      final len = major ? 12.0 : 6.0;
      canvas.drawLine(c + Offset(math.sin(a), -math.cos(a)) * (r - len),
          c + Offset(math.sin(a), -math.cos(a)) * r, tick);
    }
    void hand(double angle, double len, double w, Color col) {
      canvas.drawLine(
          c,
          c + Offset(math.sin(angle), -math.cos(angle)) * len,
          Paint()
            ..color = col
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round);
    }

    final h = (now.hour % 12 + now.minute / 60) * math.pi / 6;
    final m = (now.minute + now.second / 60) * math.pi / 30;
    hand(h, r * 0.5, 7, Colors.white);
    hand(m, r * 0.75, 4.5, Colors.white);
    if (seconds) hand(now.second * math.pi / 30, r * 0.82, 2, theme.b);
    canvas.drawCircle(c, 7, Paint()..color = theme.a);
  }

  @override
  bool shouldRepaint(covariant _AnalogPainter old) =>
      old.now != now || old.theme != theme || old.seconds != seconds;
}

/// Rute dengan transisi fade yang lambat dan halus.
Route<T> ambientRoute<T>(Widget page) => PageRouteBuilder<T>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 700),
      reverseTransitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: CurvedAnimation(parent: anim, curve: Curves.easeInOut), child: child),
    );
