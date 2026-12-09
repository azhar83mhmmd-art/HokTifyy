import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'vynora_home.dart';

// ---------------------------------------------------------------------------
// Warna & tema (sama dengan palet widget di sisi Android)
// ---------------------------------------------------------------------------

Color _al(int rgb, int a) => Color((a << 24) | (rgb & 0xFFFFFF));

const Color _white = Color(0xFFFFFFFF);
const Color _text2 = Color(0xB8FFFFFF);
const Color _text3 = Color(0x80FFFFFF);

class _Th {
  const _Th(this.name, this.a, this.b, this.bg);
  final String name;
  final int a; // aksen utama (RGB)
  final int b; // aksen kedua (RGB)
  final int bg; // warna latar kaca (RGB)
  Color get c1 => _al(a, 0xFF);
  Color get c2 => _al(b, 0xFF);
  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[c1, c2],
  );
}

const List<_Th> _themes = <_Th>[
  _Th('Aurora', 0xB7F7D2, 0x8FE8FF, 0x1A3A30),
  _Th('Midnight', 0x8FB4FF, 0xB69CFF, 0x101A3A),
  _Th('Ocean', 0x7CF2E6, 0x8FE8FF, 0x0E3A44),
  _Th('Rose', 0xFFA6D5, 0xB69CFF, 0x3A1630),
  _Th('Mono', 0xFFFFFF, 0xD0D0D6, 0x1C1C1E),
];

// ---------------------------------------------------------------------------
// Halaman
// ---------------------------------------------------------------------------

/// Halaman penuh "Dynamic Island & Widget". Dibuka dari [VynoraHomeTile].
class VynoraHomePage extends StatefulWidget {
  const VynoraHomePage({super.key});

  @override
  State<VynoraHomePage> createState() => _VynoraHomePageState();
}

class _VynoraHomePageState extends State<VynoraHomePage>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  HomeStatus _s = HomeStatus.empty;
  HomeStats _st = HomeStats.empty;
  bool _loaded = false;
  double _offset = 0;
  bool _dragging = false;

  late final AnimationController _intro;
  late final AnimationController _loop;

  _Th get _th => _themes[math.min(math.max(_s.themeId, 0), _themes.length - 1)];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final s = await VynoraHome.status();
    final st = await VynoraHome.stats();
    if (!mounted) return;
    setState(() {
      _s = s;
      _st = st;
      _loaded = true;
      if (!_dragging) _offset = s.offsetDp.toDouble();
    });
    if (!_intro.isCompleted && !_intro.isAnimating) _intro.forward();
  }

  // ---- aksi ---------------------------------------------------------------

  Future<void> _toggle(bool on) async {
    HapticFeedback.selectionClick();
    if (!on) {
      final s = await VynoraHome.setEnabled(false);
      if (mounted) setState(() => _s = s);
      return;
    }
    if (!_s.hasPermission) {
      final ok = await _explainPermission();
      if (ok != true) return;
      await VynoraHome.setEnabled(true);
      await VynoraHome.requestPermission();
      return;
    }
    final s = await VynoraHome.setEnabled(true);
    if (mounted) setState(() => _s = s);
  }

  Future<bool?> _explainPermission() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F1715),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: Color(0x33FFFFFF)),
        ),
        title: const Text(
          'Izin tampil di atas aplikasi lain',
          style: TextStyle(color: _white, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Dynamic Island adalah kapsul kecil yang melayang di atas aplikasi '
          'lain, supaya kamu bisa mengganti lagu tanpa membuka Vynora. '
          'Android mewajibkan izin ini untuk menampilkannya.\n\n'
          'Izin hanya dipakai untuk kapsul musik dan bisa dicabut kapan saja. '
          'Tanpa izin, kontrol musik tetap ada di notifikasi.',
          style: TextStyle(color: _text2, height: 1.4),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Nanti', style: TextStyle(color: _text2)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Lanjutkan', style: TextStyle(color: _th.c1)),
          ),
        ],
      ),
    );
  }

  Future<void> _pin(String kind) async {
    HapticFeedback.lightImpact();
    final ok = await VynoraHome.pinWidget(kind);
    if (!mounted || ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Tekan lama layar utama, pilih Widget, lalu cari Vynora.',
        ),
      ),
    );
  }

  Future<void> _setTheme(int id) async {
    HapticFeedback.selectionClick();
    setState(
      () => _s = HomeStatus(
        supported: _s.supported,
        hasPermission: _s.hasPermission,
        enabled: _s.enabled,
        running: _s.running,
        offsetDp: _s.offsetDp,
        canPinWidget: _s.canPinWidget,
        widgetCount: _s.widgetCount,
        widgets: _s.widgets,
        themeId: id,
        pauseMode: _s.pauseMode,
      ),
    );
    final s = await VynoraHome.setTheme(id);
    if (mounted && s.supported) setState(() => _s = s);
  }

  Future<void> _setPause(int mode) async {
    HapticFeedback.selectionClick();
    final s = await VynoraHome.setPauseMode(mode);
    if (mounted && s.supported) setState(() => _s = s);
  }

  Future<void> _setPosition(int dp) async {
    HapticFeedback.selectionClick();
    setState(() => _offset = dp.toDouble());
    await VynoraHome.setOffset(dp);
    await VynoraHome.preview();
  }

  // ---- build --------------------------------------------------------------

  Widget _reveal(int index, Widget child) {
    final start = (index * 0.09).clamp(0.0, 0.7).toDouble();
    final anim = CurveTween(
      curve: Interval(
        start,
        math.min(1.0, start + 0.45),
        curve: Curves.easeOutCubic,
      ),
    ).animate(_intro);
    return AnimatedBuilder(
      animation: anim,
      builder: (context, c) => Opacity(
        opacity: anim.value,
        child: Transform.translate(
          offset: Offset(0, 26 * (1 - anim.value)),
          child: c,
        ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF050908),
        body: Stack(
          children: <Widget>[
            _Backdrop(loop: _loop, th: _th),
            if (!_loaded)
              const Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: _white,
                  ),
                ),
              )
            else
              ListView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  18,
                  pad.top + 10,
                  18,
                  pad.bottom + 36,
                ),
                children: <Widget>[
                  _reveal(0, _topBar()),
                  const SizedBox(height: 18),
                  if (!_s.supported)
                    _reveal(1, _unsupported())
                  else ...<Widget>[
                    _reveal(1, _islandHero()),
                    const SizedBox(height: 14),
                    _reveal(2, _islandSettings()),
                    const SizedBox(height: 14),
                    _reveal(3, _streakCard()),
                    const SizedBox(height: 22),
                    _reveal(
                      4,
                      _sectionTitle(
                        'Widget layar utama',
                        'Geser untuk melihat semua pilihan. Ketuk Pasang, lalu taruh di layar utama.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    _reveal(5, _gallery()),
                    const SizedBox(height: 22),
                    _reveal(6, _themeCard()),
                    const SizedBox(height: 14),
                    _reveal(7, _help()),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: <Widget>[
        _CircleButton(
          icon: Icons.arrow_back_ios_new_rounded,
          onTap: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Pulau & Widget',
                style: TextStyle(
                  color: _white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Kontrol musik di luar aplikasi',
                style: TextStyle(color: _text3, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _unsupported() {
    return const _Glass(
      child: Text(
        'Dynamic Island dan widget hanya tersedia di Android. Pastikan Vynora '
        'dibuka dari APK hasil build, bukan dari mode web atau desktop.',
        style: TextStyle(color: _text2, height: 1.4),
      ),
    );
  }

  Widget _sectionTitle(String t, String sub) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t,
            style: const TextStyle(
              color: _white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            sub,
            style: const TextStyle(color: _text3, fontSize: 12.5, height: 1.35),
          ),
        ],
      ),
    );
  }

  // ---- hero island ---------------------------------------------------------

  Widget _islandHero() {
    final th = _th;
    return _Glass(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      glowRgb: th.a,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                'Dynamic Island',
                style: TextStyle(
                  color: _white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const Spacer(),
              _StatusChip(
                label: _s.active
                    ? 'Aktif'
                    : (_s.enabled && !_s.hasPermission ? 'Butuh izin' : 'Mati'),
                color: _s.active
                    ? th.c1
                    : (_s.enabled && !_s.hasPermission
                          ? const Color(0xFFFFC46B)
                          : _text3),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _IslandMock(loop: _loop, th: th),
          const SizedBox(height: 14),
          Text(
            _s.active
                ? 'Kapsul musik melayang di atas layar saat Vynora ada di latar belakang. Ketuk kapsul untuk memperbesar.'
                : (_s.enabled && !_s.hasPermission
                      ? 'Satu langkah lagi: beri izin tampil di atas aplikasi lain.'
                      : 'Ganti lagu, jeda, dan geser progres dari kapsul di atas layar tanpa membuka Vynora.'),
            style: const TextStyle(color: _text2, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _PillButton(
                  label: _s.active ? 'Matikan' : 'Aktifkan',
                  icon: _s.active
                      ? Icons.power_settings_new_rounded
                      : Icons.bolt_rounded,
                  filled: !_s.active,
                  th: th,
                  onTap: () => _toggle(!_s.active),
                ),
              ),
              if (_s.active) ...<Widget>[
                const SizedBox(width: 10),
                Expanded(
                  child: _PillButton(
                    label: 'Tes di layar',
                    icon: Icons.play_arrow_rounded,
                    filled: false,
                    th: th,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      VynoraHome.preview();
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ---- pengaturan island ---------------------------------------------------

  Widget _islandSettings() {
    final th = _th;
    return _Glass(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SettingRow(
            icon: Icons.blur_circular_rounded,
            title: 'Tampilkan Dynamic Island',
            subtitle: _s.active
                ? 'Muncul saat musik diputar dan Vynora ditutup.'
                : 'Nyalakan untuk memakai kapsul musik.',
            th: th,
            trailing: _Toggle(value: _s.active, th: th, onChanged: _toggle),
          ),
          if (_s.enabled && !_s.hasPermission) ...<Widget>[
            const SizedBox(height: 12),
            _Banner(
              th: th,
              text: 'Android belum memberi izin tampil di atas aplikasi lain.',
              action: 'Beri izin',
              onTap: () async {
                final ok = await _explainPermission();
                if (ok == true) await VynoraHome.requestPermission();
              },
            ),
          ],
          if (_s.active) ...<Widget>[
            const _Hairline(),
            _label('Posisi vertikal', '${_offset.round()} dp'),
            const SizedBox(height: 4),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 5,
                activeTrackColor: th.c1,
                inactiveTrackColor: const Color(0x26FFFFFF),
                thumbColor: _white,
                overlayColor: _al(th.a, 0x30),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
              ),
              child: Slider(
                value: _offset.clamp(-8.0, 48.0).toDouble(),
                min: -8,
                max: 48,
                divisions: 56,
                onChangeStart: (_) => _dragging = true,
                onChanged: (v) => setState(() => _offset = v),
                onChangeEnd: (v) async {
                  _dragging = false;
                  await VynoraHome.setOffset(v.round());
                  await VynoraHome.preview();
                },
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _MiniChip(
                  label: 'Pas bar status',
                  selected: _offset.round() == 0,
                  th: th,
                  onTap: () => _setPosition(0),
                ),
                _MiniChip(
                  label: 'Turun sedikit',
                  selected: _offset.round() == 12,
                  th: th,
                  onTap: () => _setPosition(12),
                ),
                _MiniChip(
                  label: 'Turun',
                  selected: _offset.round() == 24,
                  th: th,
                  onTap: () => _setPosition(24),
                ),
              ],
            ),
            const _Hairline(),
            _label('Saat musik dijeda', ''),
            const SizedBox(height: 10),
            _Segmented(
              labels: const <String>[
                'Sembunyi 8 dtk',
                'Sembunyi 30 dtk',
                'Tetap tampil',
              ],
              index: math.min(math.max(_s.pauseMode, 0), 2),
              th: th,
              onChanged: _setPause,
            ),
          ],
        ],
      ),
    );
  }

  Widget _label(String t, String value) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            t,
            style: const TextStyle(
              color: _white,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (value.isNotEmpty)
          Text(value, style: const TextStyle(color: _text3, fontSize: 12.5)),
      ],
    );
  }

  // ---- streak --------------------------------------------------------------

  Widget _streakCard() {
    final th = _th;
    final st = _st;
    final active = st.streak > 0;
    return _Glass(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      glowRgb: active ? th.a : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              _Flame(loop: _loop, th: th, active: active, size: 58),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          '${st.streak}',
                          style: const TextStyle(
                            color: _white,
                            fontSize: 38,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Text(
                            'hari beruntun',
                            style: TextStyle(color: _text2, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      st.countedToday
                          ? 'Hari ini ${st.todayMinutes} menit. Api aman.'
                          : (active
                                ? 'Putar lagu hari ini agar apimu tidak padam.'
                                : 'Putar lagu 1 menit untuk memulai streak.'),
                      style: const TextStyle(
                        color: _text3,
                        fontSize: 12.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _WeekBars(st: st, th: th),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _Stat(label: 'Terbaik', value: '${st.best} hari'),
              const SizedBox(width: 10),
              _Stat(
                label: 'Minggu ini',
                value: _fmt(st.weekMs.fold<int>(0, (a, b) => a + b)),
              ),
              const SizedBox(width: 10),
              _Stat(label: 'Total', value: _fmt(st.totalMs)),
            ],
          ),
        ],
      ),
    );
  }

  static String _fmt(int ms) {
    final m = ms ~/ 60000;
    if (m < 60) return '$m mnt';
    final h = m ~/ 60;
    if (h < 100) return '$h j ${m % 60} mnt';
    return '$h j';
  }

  // ---- galeri widget -------------------------------------------------------

  Widget _gallery() {
    final th = _th;
    final items = <_WidgetSpec>[
      _WidgetSpec(
        'player',
        'Pemutar',
        'Cover, progres, dan tombol kontrol. Ukuran bisa diubah.',
        262,
        _PreviewKind.player,
      ),
      _WidgetSpec(
        'streak',
        'Streak',
        'Api menyala dan jejak 7 hari mendengarkan.',
        158,
        _PreviewKind.streak,
      ),
      _WidgetSpec(
        'stats',
        'Statistik',
        'Menit hari ini dan grafik batang seminggu.',
        262,
        _PreviewKind.stats,
      ),
      _WidgetSpec(
        'clock',
        'Jam',
        'Jam besar, tanggal, pemutar mini, dan streak.',
        262,
        _PreviewKind.clock,
      ),
      _WidgetSpec(
        'cover',
        'Sampul',
        'Cover memenuhi widget dengan tombol putar.',
        158,
        _PreviewKind.cover,
      ),
    ];
    return SizedBox(
      height: 300,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: items.length,
        separatorBuilder: (context, i) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final w = items[i];
          final count = _s.widgets[w.kind] ?? 0;
          return _WidgetTile(
            spec: w,
            th: th,
            st: _st,
            count: count,
            canPin: _s.canPinWidget,
            onPin: () => _pin(w.kind),
          );
        },
      ),
    );
  }

  // ---- tema ---------------------------------------------------------------

  Widget _themeCard() {
    final th = _th;
    return _Glass(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Warna kaca widget',
                  style: TextStyle(
                    color: _white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                th.name,
                style: TextStyle(color: th.c1, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Berlaku untuk semua widget sekaligus.',
            style: TextStyle(color: _text3, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              for (var i = 0; i < _themes.length; i++)
                _ThemeDot(
                  th: _themes[i],
                  selected: i == _s.themeId,
                  onTap: () => _setTheme(i),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _help() {
    return _Glass(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Island tidak muncul?',
            style: TextStyle(
              color: _white,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Text(
              'Di Xiaomi, Oppo, atau Vivo, buka info aplikasi lalu izinkan '
              '"Tampilkan jendela pop-up saat berjalan di latar belakang" dan '
              'mulai otomatis. Matikan juga penghemat baterai untuk Vynora.',
              style: TextStyle(color: _text3, fontSize: 12.5, height: 1.4),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: VynoraHome.openAppSettings,
              icon: Icon(Icons.open_in_new_rounded, size: 18, color: _th.c1),
              label: Text(
                'Buka info aplikasi',
                style: TextStyle(color: _th.c1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tile untuk halaman Pengaturan
// ---------------------------------------------------------------------------

/// Baris kaca untuk halaman Pengaturan. Taruh satu baris ini saja:
///   const VynoraHomeTile()
class VynoraHomeTile extends StatefulWidget {
  const VynoraHomeTile({super.key});

  @override
  State<VynoraHomeTile> createState() => _VynoraHomeTileState();
}

class _VynoraHomeTileState extends State<VynoraHomeTile>
    with WidgetsBindingObserver {
  HomeStatus _s = HomeStatus.empty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final s = await VynoraHome.status();
    if (mounted) setState(() => _s = s);
  }

  Future<void> _open() async {
    HapticFeedback.selectionClick();
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (context, a, b) => const VynoraHomePage(),
        transitionsBuilder: (context, a, b, child) {
          final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final th = _themes[math.min(math.max(_s.themeId, 0), _themes.length - 1)];
    final sub = !_s.supported
        ? 'Hanya tersedia di Android'
        : (_s.active
              ? 'Island aktif · ${_s.widgetCount} widget terpasang'
              : 'Island mati · ${_s.widgetCount} widget terpasang');
    return GestureDetector(
      onTap: _open,
      child: _Glass(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        child: Row(
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: th.gradient,
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.blur_circular_rounded,
                color: Color(0xFF07100E),
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Dynamic Island & Widget',
                    style: TextStyle(
                      color: _white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(color: _text3, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _text3),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Komponen kaca
// ---------------------------------------------------------------------------

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.loop, required this.th});
  final Animation<double> loop;
  final _Th th;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      builder: (context, _) {
        final t = loop.value * math.pi * 2;
        return Stack(
          children: <Widget>[
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0xFF07100E),
                    Color(0xFF050908),
                    Color(0xFF080B12),
                  ],
                ),
              ),
              child: SizedBox.expand(),
            ),
            _blob(
              Alignment(-1.0 + 0.25 * math.sin(t), -0.85 + 0.1 * math.cos(t)),
              320,
              th.a,
              0x38,
            ),
            _blob(
              Alignment(1.1 + 0.2 * math.cos(t), -0.1 + 0.15 * math.sin(t)),
              300,
              th.b,
              0x30,
            ),
            _blob(
              Alignment(-0.4 + 0.3 * math.sin(t + 1), 1.05),
              340,
              th.a,
              0x22,
            ),
          ],
        );
      },
    );
  }

  Widget _blob(Alignment al, double size, int rgb, int alpha) {
    return Align(
      alignment: al,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: <Color>[_al(rgb, alpha), _al(rgb, 0)],
            ),
          ),
        ),
      ),
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 26,
    this.glowRgb,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final int? glowRgb;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Color(0x26FFFFFF), Color(0x0AFFFFFF)],
            ),
            border: Border.all(color: const Color(0x2EFFFFFF), width: 1),
            boxShadow: glowRgb == null
                ? null
                : <BoxShadow>[
                    BoxShadow(
                      color: _al(glowRgb!, 0x22),
                      blurRadius: 40,
                      spreadRadius: -6,
                    ),
                  ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x1AFFFFFF),
              border: Border.all(color: const Color(0x2EFFFFFF)),
            ),
            child: Icon(icon, color: _white, size: 18),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: const Color(0x14FFFFFF),
        border: Border.all(color: const Color(0x26FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.th,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final _Th th;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: filled ? th.gradient : null,
          color: filled ? null : const Color(0x1AFFFFFF),
          border: filled ? null : Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              icon,
              size: 20,
              color: filled ? const Color(0xFF07100E) : _white,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: filled ? const Color(0xFF07100E) : _white,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.value,
    required this.th,
    required this.onChanged,
  });
  final bool value;
  final _Th th;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        width: 54,
        height: 32,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: value ? th.gradient : null,
          color: value ? null : const Color(0x33FFFFFF),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: _white,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.th,
    required this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final _Th th;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: _al(th.a, 0x26),
          ),
          child: Icon(icon, color: th.c1, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  color: _white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _text3,
                  fontSize: 12.5,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        trailing,
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.th,
    required this.text,
    required this.action,
    required this.onTap,
  });
  final _Th th;
  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: const Color(0x22FFC46B),
        border: Border.all(color: const Color(0x44FFC46B)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.shield_outlined, color: Color(0xFFFFC46B), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: _text2,
                fontSize: 12.5,
                height: 1.3,
              ),
            ),
          ),
          TextButton(
            onPressed: onTap,
            child: Text(
              action,
              style: const TextStyle(
                color: Color(0xFFFFC46B),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: Divider(height: 1, thickness: 1, color: Color(0x1FFFFFFF)),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.selected,
    required this.th,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final _Th th;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected ? _al(th.a, 0x33) : const Color(0x14FFFFFF),
          border: Border.all(color: selected ? th.c1 : const Color(0x26FFFFFF)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? th.c1 : _text2,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.labels,
    required this.index,
    required this.th,
    required this.onChanged,
  });
  final List<String> labels;
  final int index;
  final _Th th;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: const Color(0x14FFFFFF),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: i == index ? th.gradient : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: i == index ? const Color(0xFF07100E) : _text2,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0x12FFFFFF),
          border: Border.all(color: const Color(0x1AFFFFFF)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: const TextStyle(color: _text3, fontSize: 11)),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _white,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeDot extends StatelessWidget {
  const _ThemeDot({
    required this.th,
    required this.selected,
    required this.onTap,
  });
  final _Th th;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutBack,
            width: 54,
            height: 54,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? th.c1 : const Color(0x26FFFFFF),
                width: selected ? 2 : 1,
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[_al(th.bg, 0xFF), th.c1, th.c2],
                  stops: const <double>[0.0, 0.55, 1.0],
                ),
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      color: Color(0xFF07100E),
                      size: 22,
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            th.name,
            style: TextStyle(
              color: selected ? th.c1 : _text3,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Island mock (animasi hidup, ketuk untuk membesar)
// ---------------------------------------------------------------------------

class _IslandMock extends StatefulWidget {
  const _IslandMock({required this.loop, required this.th});
  final Animation<double> loop;
  final _Th th;

  @override
  State<_IslandMock> createState() => _IslandMockState();
}

class _IslandMockState extends State<_IslandMock> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final th = widget.th;
    return Container(
      height: 128,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[_al(th.bg, 0x99), const Color(0x66000000)],
        ),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _open = !_open);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutBack,
              width: _open ? 290 : 168,
              height: _open ? 96 : 38,
              padding: EdgeInsets.symmetric(
                horizontal: _open ? 14 : 8,
                vertical: _open ? 12 : 4,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_open ? 30 : 20),
                color: const Color(0xFF000000),
                border: Border.all(color: _al(th.a, 0x40)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: _al(th.a, 0x30),
                    blurRadius: 24,
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: _open ? _expanded(th) : _compact(th),
            ),
          ),
        ),
      ),
    );
  }

  Widget _art(_Th th, double s) {
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(s * 0.28),
        gradient: th.gradient,
      ),
      child: Icon(
        Icons.music_note_rounded,
        size: s * 0.55,
        color: const Color(0xFF07100E),
      ),
    );
  }

  Widget _eq(_Th th, double h) {
    return AnimatedBuilder(
      animation: widget.loop,
      builder: (context, _) {
        final t = widget.loop.value * math.pi * 2 * 6;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            for (var i = 0; i < 4; i++)
              Container(
                width: 3,
                height: h * (0.35 + 0.65 * (math.sin(t + i * 1.4).abs())),
                margin: const EdgeInsets.symmetric(horizontal: 1.2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: i.isEven ? th.c1 : th.c2,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _compact(_Th th) {
    return Row(
      children: <Widget>[
        _art(th, 26),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'Dynamic Island',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(height: 18, child: _eq(th, 18)),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _expanded(_Th th) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Row(
          children: <Widget>[
            _art(th, 44),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    'Pratinjau tampilan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text('Vynora', style: TextStyle(color: _text3, fontSize: 12)),
                ],
              ),
            ),
            SizedBox(height: 22, child: _eq(th, 22)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            const Text('1:04', style: TextStyle(color: _text3, fontSize: 10)),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 4,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: const Color(0x33FFFFFF),
                ),
                child: FractionallySizedBox(
                  widthFactor: 0.32,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      gradient: th.gradient,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text('3:20', style: TextStyle(color: _text3, fontSize: 10)),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Api streak & grafik minggu
// ---------------------------------------------------------------------------

class _Flame extends StatelessWidget {
  const _Flame({
    required this.loop,
    required this.th,
    required this.active,
    required this.size,
  });
  final Animation<double> loop;
  final _Th th;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      builder: (context, _) {
        final t = loop.value * math.pi * 2 * 5;
        final pulse = active ? (0.5 + 0.5 * math.sin(t)) : 0.0;
        return SizedBox(
          width: size + 10,
          height: size + 10,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              if (active)
                Container(
                  width: size * (0.9 + 0.12 * pulse),
                  height: size * (0.9 + 0.12 * pulse),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        _al(th.a, (0x66 + 0x30 * pulse).round()),
                        _al(th.a, 0),
                      ],
                    ),
                  ),
                ),
              Transform.scale(
                scale: active ? 1 + 0.05 * pulse : 1,
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (r) =>
                      (active
                              ? th.gradient
                              : const LinearGradient(
                                  colors: <Color>[
                                    Color(0x55FFFFFF),
                                    Color(0x33FFFFFF),
                                  ],
                                ))
                          .createShader(r),
                  child: Icon(
                    Icons.local_fire_department_rounded,
                    size: size,
                    color: _white,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.st, required this.th});
  final HomeStats st;
  final _Th th;

  @override
  Widget build(BuildContext context) {
    final maxMs = math.max(10 * 60000, st.weekMs.fold<int>(0, math.max));
    return SizedBox(
      height: 92,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: 0,
                          end: (st.weekMs[i] / maxMs)
                              .clamp(0.0, 1.0)
                              .toDouble(),
                        ),
                        duration: Duration(milliseconds: 600 + i * 70),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => Container(
                          width: 16,
                          height: 16 + 52 * v,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: i == 6 ? th.gradient : null,
                            color: i == 6
                                ? null
                                : (st.weekMs[i] > 0
                                      ? const Color(0x66FFFFFF)
                                      : const Color(0x1FFFFFFF)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    st.weekInitials[i],
                    style: TextStyle(
                      color: i == 6 ? _white : _text3,
                      fontSize: 11,
                      fontWeight: i == 6 ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Galeri widget (pratinjau digambar di Flutter, mengikuti tema)
// ---------------------------------------------------------------------------

enum _PreviewKind { player, streak, stats, clock, cover }

class _WidgetSpec {
  const _WidgetSpec(this.kind, this.title, this.desc, this.width, this.preview);
  final String kind;
  final String title;
  final String desc;
  final double width;
  final _PreviewKind preview;
}

class _WidgetTile extends StatelessWidget {
  const _WidgetTile({
    required this.spec,
    required this.th,
    required this.st,
    required this.count,
    required this.canPin,
    required this.onPin,
  });

  final _WidgetSpec spec;
  final _Th th;
  final HomeStats st;
  final int count;
  final bool canPin;
  final VoidCallback onPin;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: spec.width,
      child: _Glass(
        radius: 26,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              height: 130,
              child: _WidgetPreview(kind: spec.preview, th: th, st: st),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      spec.title,
                      style: const TextStyle(
                        color: _white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (count > 0)
                    Text(
                      '$count terpasang',
                      style: TextStyle(
                        color: th.c1,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                spec.desc,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _text3,
                  fontSize: 11.5,
                  height: 1.3,
                ),
              ),
            ),
            const Spacer(),
            if (canPin)
              _PillButton(
                label: 'Pasang',
                icon: Icons.add_rounded,
                filled: true,
                th: th,
                onTap: onPin,
              )
            else
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(
                  'Tekan lama layar utama, pilih Widget, cari Vynora.',
                  style: TextStyle(color: _text3, fontSize: 11, height: 1.3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({
    required this.kind,
    required this.th,
    required this.st,
  });
  final _PreviewKind kind;
  final _Th th;
  final HomeStats st;

  BoxDecoration get _card => BoxDecoration(
    borderRadius: BorderRadius.circular(22),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        _al(th.bg, 0xF0),
        const Color(0xF0101214),
        _al(th.bg, 0xC0),
      ],
    ),
    border: Border.all(color: _al(th.a, 0x66)),
  );

  @override
  Widget build(BuildContext context) {
    switch (kind) {
      case _PreviewKind.player:
        return Container(
          decoration: _card,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: th.gradient,
                ),
                child: const Icon(
                  Icons.music_note_rounded,
                  color: Color(0xFF07100E),
                  size: 30,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Judul lagu',
                      style: TextStyle(
                        color: _white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'Artis',
                      style: TextStyle(color: _text3, fontSize: 11),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 4,
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: const Color(0x33FFFFFF),
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 0.45,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: th.gradient,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.skip_previous_rounded,
                          color: _white,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: th.gradient,
                          ),
                          child: const Icon(
                            Icons.pause_rounded,
                            color: Color(0xFF07100E),
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.skip_next_rounded,
                          color: _white,
                          size: 20,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      case _PreviewKind.streak:
        return Container(
          decoration: _card,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.local_fire_department_rounded,
                    color: th.c1,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'STREAK',
                    style: TextStyle(
                      color: _text2,
                      fontSize: 9,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Text(
                '${st.streak}',
                style: const TextStyle(
                  color: _white,
                  fontSize: 34,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Text(
                'hari beruntun',
                style: TextStyle(color: _text2, fontSize: 10.5),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  for (var i = 0; i < 7; i++)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: st.weekMs[i] >= st.goalMs
                            ? th.gradient
                            : null,
                        border: st.weekMs[i] >= st.goalMs
                            ? null
                            : Border.all(color: const Color(0x55FFFFFF)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      case _PreviewKind.stats:
        final maxMs = math.max(10 * 60000, st.weekMs.fold<int>(0, math.max));
        return Container(
          decoration: _card,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: const Color(0x26FFFFFF),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.local_fire_department_rounded,
                            color: th.c1,
                            size: 11,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${st.streak} hari',
                            style: const TextStyle(
                              color: _white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'HARI INI',
                      style: TextStyle(
                        color: _text2,
                        fontSize: 8.5,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      '${st.todayMinutes}',
                      style: const TextStyle(
                        color: _white,
                        fontSize: 30,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'menit',
                      style: TextStyle(color: _text2, fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    for (var i = 0; i < 7; i++)
                      Container(
                        width: 8,
                        height:
                            10 +
                            56 *
                                (st.weekMs[i] / maxMs)
                                    .clamp(0.0, 1.0)
                                    .toDouble(),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: i == 6 ? th.gradient : null,
                          color: i == 6 ? null : const Color(0x44FFFFFF),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      case _PreviewKind.clock:
        return Container(
          decoration: _card,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '09:41',
                          style: TextStyle(
                            color: _white,
                            fontSize: 30,
                            height: 1.05,
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                        Text(
                          'Rabu, 9 Des',
                          style: TextStyle(color: _text2, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: const Color(0x26FFFFFF),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.local_fire_department_rounded,
                          color: th.c1,
                          size: 11,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${st.streak}',
                          style: const TextStyle(
                            color: _white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: const Color(0x33000000),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        gradient: th.gradient,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Judul lagu',
                        maxLines: 1,
                        style: TextStyle(
                          color: _white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: th.gradient,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Color(0xFF07100E),
                        size: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      case _PreviewKind.cover:
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[th.c1, th.c2, _al(th.bg, 0xFF)],
            ),
            border: Border.all(color: _al(th.a, 0x99)),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 0, 8, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0x00000000), Color(0xCC000000)],
                stops: <double>[0.35, 1.0],
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                const Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Judul lagu',
                        maxLines: 1,
                        style: TextStyle(
                          color: _white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Artis',
                        maxLines: 1,
                        style: TextStyle(color: _text2, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: th.gradient,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Color(0xFF07100E),
                    size: 17,
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }
}
