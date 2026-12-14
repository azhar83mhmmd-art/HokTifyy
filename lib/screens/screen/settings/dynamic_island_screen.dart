import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:streambeats/blocs/media_player/streambeats_player_cubit.dart';
import 'package:streambeats/core/island/island_bridge.dart';
import 'package:streambeats/core/island/island_settings.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/core/widgets/vynora_ui.dart';
import 'package:streambeats/utils/load_image.dart';
import 'package:streambeats/utils/pallete_generator.dart';

/// Pengaturan > Personalisasi > Dynamic Island dan widget.
/// Buka dengan `DynamicIslandScreen.open(context)`.
class DynamicIslandScreen extends StatefulWidget {
  const DynamicIslandScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const DynamicIslandScreen()));

  @override
  State<DynamicIslandScreen> createState() => _DynamicIslandScreenState();
}

class _DynamicIslandScreenState extends State<DynamicIslandScreen>
    with WidgetsBindingObserver {
  final settings = IslandSettings.instance;
  final bridge = IslandBridge.instance;

  bool _hasPermission = false;
  bool _previewExpanded = false;
  Color? _coverColor;
  String? _coverFor;
  StreamSubscription<MediaItem?>? _sub;
  MediaItem? _item;
  bool _playing = false;
  StreamSubscription<bool>? _playSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    settings.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    _checkPermission();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final player = context.read<StreamBeatsPlayerCubit>().streambeatsPlayer;
      IslandController.instance.attach(player);
      _item = player.mediaItem.valueOrNull;
      _playing = player.engine.playing;
      _loadCover(_item?.artUri?.toString());
      _sub = player.mediaItem.listen((mi) {
        if (!mounted) return;
        setState(() => _item = mi);
        _loadCover(mi?.artUri?.toString());
      });
      _playSub = player.engine.playingStream.listen((p) {
        if (mounted) setState(() => _playing = p);
      });
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _playSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final ok = await bridge.hasPermission();
    if (mounted) setState(() => _hasPermission = ok);
  }

  Future<void> _loadCover(String? url) async {
    if (url == null || url.isEmpty || url == _coverFor) return;
    _coverFor = url;
    try {
      final p = await getPalleteFromImage(url);
      if (!mounted || _coverFor != url) return;
      setState(() => _coverColor = p.vibrantColor?.color ?? p.dominantColor?.color);
    } catch (_) {}
  }

  bool get _systemDark =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark;

  void _change(IslandConfig Function(IslandConfig) f) {
    HapticFeedback.selectionClick();
    settings.update(f);
  }

  Future<void> _toggleEnabled(bool v) async {
    if (v && !_hasPermission) {
      await bridge.requestPermission();
      if (mounted && bridge.pluginMissing) _snack('Kode Android untuk Dynamic Island belum dipasang. Lihat PASANG-DYNAMIC-ISLAND.md.');
    }
    _change((c) => c.copyWith(enabled: v));
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<IslandConfig>(
      valueListenable: settings.config,
      builder: (context, c, _) {
        final appearance =
            resolveIslandAppearance(c, cover: _coverColor, systemDark: _systemDark);
        return DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF0F1114),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: [Color(0xFF231B45), Color(0xFF0F1114)],
            ),
          ),
          child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            centerTitle: true,
            backgroundColor: Colors.transparent,
            scrolledUnderElevation: 0,
            toolbarHeight: 72,
            title: const Text('Dynamic Island dan widget',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            leadingWidth: 72,
            leading: const VynoraBackButton(),
          ),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _preview(c, appearance),
            ),
            Expanded(child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 18),
                child: Text(
                  switch (c.touch) {
                    IslandTouch.openCard => 'Ketuk kapsul untuk membuka kartu',
                    IslandTouch.openApp => 'Ketuk kapsul untuk membuka aplikasi',
                    IslandTouch.playPause => 'Ketuk kapsul untuk memutar atau menjeda',
                  },
                  style: const TextStyle(fontSize: 14, color: AppTheme.mutedGray),
                ),
              ),
              _group([
                _row(
                  CupertinoIcons.device_phone_portrait,
                  'Dynamic Island',
                  'Lagu tampil di atas aplikasi lain',
                  VynoraToggle(value: c.enabled, onChanged: _toggleEnabled),
                  () => _toggleEnabled(!c.enabled),
                ),
                _row(
                  CupertinoIcons.checkmark_shield,
                  'Izin Android',
                  _hasPermission
                      ? 'Izin tampil di atas aplikasi lain sudah diberikan'
                      : 'Dibutuhkan agar kapsul bisa tampil di luar aplikasi',
                  _hasPermission
                      ? const Icon(Icons.check_circle_rounded,
                          color: AppTheme.vynoraAccentAlt)
                      : const _Chip('Berikan'),
                  _hasPermission ? () => _snack('Izin sudah aktif.') : () async {
                    await bridge.requestPermission();
                    if (mounted && bridge.pluginMissing) {
                      _snack('Kode Android untuk Dynamic Island belum dipasang.');
                    }
                  },
                ),
              ]),
              const _Label('Gaya'),
              _styleCard(c),
              const _Label('Siap pakai'),
              _presetCard(c),
              const _Label('Atur'),
              _group([
                _row(Icons.palette_outlined, 'Warna dan cahaya',
                    'Aksen, cahaya, transparansi, blur', _chev(), () => _colorSheet()),
                _row(CupertinoIcons.device_phone_portrait, 'Kapsul',
                    'Bentuk, animasi, perilaku saat dijeda atau diganti', _chev(),
                    () => _capsuleSheet()),
                _row(CupertinoIcons.square_grid_2x2, 'Kartu', 'Isi kartu saat kapsul dibuka',
                    _chev(label: c.card == IslandCardMode.card ? 'Kartu' : 'Ringkas'),
                    () => _cardSheet()),
                _row(CupertinoIcons.play_circle, 'Sampul', 'Bentuk gambar sampul di kapsul',
                    _Chip(switch (c.coverShape) {
                      IslandCoverShape.box => 'Kotak',
                      IslandCoverShape.circle => 'Lingkaran',
                      IslandCoverShape.soft => 'Membulat',
                    }),
                    () => _coverShapeSheet()),
                _row(CupertinoIcons.placemark, 'Letak dan ukuran', 'Ukuran dan jarak dari atas layar',
                    _chev(label: switch (c.size) {
                      IslandSize.small => 'Kecil',
                      IslandSize.medium => 'Sedang',
                      IslandSize.large => 'Besar',
                    }),
                    () => _positionSheet()),
                _row(CupertinoIcons.hand_raised, 'Sentuhan', 'Aksi saat kapsul diketuk',
                    _chev(label: switch (c.touch) {
                      IslandTouch.openCard => 'Buka kartu',
                      IslandTouch.openApp => 'Buka aplikasi',
                      IslandTouch.playPause => 'Putar/jeda',
                    }),
                    () => _touchSheet()),
              ]),
              const SizedBox(height: 22),
              _group([
                _row(CupertinoIcons.arrow_clockwise, 'Atur ulang Dynamic Island', null,
                    null, _confirmReset),
              ]),
              const _Label('Widget'),
              _group([
                _row(CupertinoIcons.square_grid_3x2, 'Tambah widget',
                    'Pasang widget Vynora ke layar utama', _chev(), _widgetSheet),
              ]),
            ],
          )),
          ]),
        ),
        );
      },
    );
  }

  // --------------------------------------------------------------- preview

  Widget _preview(IslandConfig c, IslandAppearance a) {
    final title = _item?.title ?? 'Belum ada lagu';
    final artist = _item?.artist ?? 'Putar lagu untuk melihat pratinjau';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF242A33),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          children: [
            // maket bilah status ponsel
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: i == 2 ? 14 : 10,
                      height: 5,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(3)),
                    ),
                ]),
                Container(
                  width: 14,
                  height: 14,
                  decoration: const BoxDecoration(
                      color: Colors.black, shape: BoxShape.circle),
                ),
                Container(
                  width: 28,
                  height: 12,
                  decoration: BoxDecoration(
                      border: Border.all(color: Colors.white70, width: 1.5),
                      borderRadius: BorderRadius.circular(7)),
                ),
              ],
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () {
                switch (c.touch) {
                  case IslandTouch.openCard:
                    HapticFeedback.selectionClick();
                    setState(() => _previewExpanded = !_previewExpanded);
                  case IslandTouch.openApp:
                    _snack('Di luar aplikasi, ketukan ini membuka Vynora.');
                  case IslandTouch.playPause:
                    _snack('Di luar aplikasi, ketukan ini memutar atau menjeda.');
                }
              },
              child: AnimatedSize(
                duration: Duration(milliseconds: c.animate ? 260 : 0),
                curve: Curves.easeOutCubic,
                child: (_previewExpanded && c.touch == IslandTouch.openCard)
                    ? _CardPreview(
                        c: c, a: a, coverUrl: _item?.artUri?.toString(),
                        title: title, artist: artist, playing: _playing)
                    : IslandCapsuleView(
                        c: c, a: a, coverUrl: _item?.artUri?.toString(),
                        playing: _playing),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ gaya/preset

  Widget _styleCard(IslandConfig c) {
    Widget tile(IslandStyle s, String label) => _StyleTile(
          selected: c.style == s,
          label: label,
          onTap: () => _change((x) => x.copyWith(style: s, preset: IslandPreset.custom)),
          child: IslandCapsuleView(
            c: c.copyWith(style: s, opacity: c.opacity),
            a: resolveIslandAppearance(c.copyWith(style: s),
                cover: _coverColor, systemDark: _systemDark),
            coverUrl: null,
            playing: false,
            scale: 0.62,
            animate: false,
          ),
        );

    Widget sub(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 0, 10),
          child: Text(t,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.mutedGray)),
        );

    return DecoratedBox(
      decoration: _groupDecoration(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            sub('Polos'),
            Row(children: [
              Expanded(child: tile(IslandStyle.black, 'Hitam')),
              const SizedBox(width: 10),
              Expanded(child: tile(IslandStyle.white, 'Putih')),
              const SizedBox(width: 10),
              Expanded(child: tile(IslandStyle.auto, 'Otomatis')),
            ]),
            sub('Kaca'),
            Row(children: [
              Expanded(child: tile(IslandStyle.glassBlur, 'Buram')),
              const SizedBox(width: 10),
              Expanded(child: tile(IslandStyle.glassClear, 'Bening')),
              const SizedBox(width: 10),
              const Expanded(child: SizedBox()),
            ]),
            sub('Warna'),
            Row(children: [
              Expanded(child: tile(IslandStyle.cover, 'Sampul')),
              const SizedBox(width: 10),
              Expanded(child: tile(IslandStyle.gradient, 'Gradasi')),
              const SizedBox(width: 10),
              const Expanded(child: SizedBox()),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _presetCard(IslandConfig c) {
    const names = {
      IslandPreset.night: 'Malam',
      IslandPreset.day: 'Siang',
      IslandPreset.dew: 'Embun',
      IslandPreset.crystal: 'Kristal',
      IslandPreset.dusk: 'Senja',
    };
    return DecoratedBox(
      decoration: _groupDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            for (final p in names.keys) ...[
              Expanded(
                child: Builder(builder: (context) {
                  final pc = c.withPreset(p);
                  return _StyleTile(
                    selected: c.preset == p,
                    label: names[p]!,
                    compact: true,
                    onTap: () => _change((x) => x.withPreset(p)),
                    child: IslandCapsuleView(
                      c: pc,
                      a: resolveIslandAppearance(pc,
                          cover: _coverColor, systemDark: _systemDark),
                      coverUrl: null,
                      playing: false,
                      scale: 0.4,
                      animate: false,
                    ),
                  );
                }),
              ),
              if (p != IslandPreset.dusk) const SizedBox(width: 6),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- sheets

  Future<void> _sheet(String title, Widget Function(IslandConfig c) body) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.darkSlate,
      builder: (ctx) => SafeArea(
        child: ValueListenableBuilder<IslandConfig>(
          valueListenable: settings.config,
          builder: (_, c, __) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                body(c),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sliderRow(String label, String value, double v, double min, double max,
      ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          Text(value, style: const TextStyle(fontSize: 14, color: AppTheme.mutedGray)),
        ]),
        Slider(value: v.clamp(min, max).toDouble(), min: min, max: max, onChanged: onChanged),
      ],
    );
  }

  Widget _switchRow(String label, String desc, bool v, ValueChanged<bool> onChanged) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(desc,
                  style: const TextStyle(fontSize: 13, color: AppTheme.mutedGray, height: 1.3)),
            ]),
          ),
          const SizedBox(width: 12),
          VynoraToggle(value: v, onChanged: onChanged),
        ]),
      );

  void _colorSheet() {
    const swatches = [
      Color(0xFFFFB454), Color(0xFFFF7A59), Color(0xFFFF5C8A), Color(0xFF9B8CFF),
      Color(0xFF5CE1E6), Color(0xFF5EFF43), Color(0xFFFFFFFF), Color(0xFF8B5E34),
    ];
    _sheet('Warna dan cahaya', (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Warna aksen',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Dipakai pada waveform di kapsul.',
            style: TextStyle(fontSize: 13, color: AppTheme.mutedGray)),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final s in swatches)
            GestureDetector(
              onTap: () => _change((x) => x.copyWith(accent: s, preset: IslandPreset.custom)),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: s,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: c.accent.toARGB32() == s.toARGB32()
                        ? Colors.white
                        : Colors.white24,
                    width: c.accent.toARGB32() == s.toARGB32() ? 3 : 1,
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        _sliderRow('Cahaya aksen', '${(c.glow * 100).round()}%', c.glow, 0, 1,
            (v) => settings.update((x) => x.copyWith(glow: v, preset: IslandPreset.custom))),
        _sliderRow('Transparansi kapsul', '${(c.opacity * 100).round()}%', c.opacity, 0.3, 1,
            (v) => settings.update((x) => x.copyWith(opacity: v, preset: IslandPreset.custom))),
        _switchRow('Blur latar', 'Mengaburkan latar di belakang kapsul kaca (Android 12 ke atas).',
            c.blur, (v) => _change((x) => x.copyWith(blur: v, preset: IslandPreset.custom))),
      ],
    ));
  }

  void _capsuleSheet() {
    _sheet('Kapsul', (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Bentuk', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        VynoraSegmented<IslandShape>(
          values: IslandShape.values,
          labels: const ['Pil', 'Membulat', 'Persegi'],
          selected: c.shape,
          onChanged: (v) => settings.update((x) => x.copyWith(shape: v)),
        ),
        const SizedBox(height: 14),
        _switchRow('Animasi', 'Kapsul muncul dan membuka dengan transisi halus.', c.animate,
            (v) => _change((x) => x.copyWith(animate: v))),
        const SizedBox(height: 6),
        const Text('Saat musik dijeda',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        VynoraSegmented<IslandOnPause>(
          values: IslandOnPause.values,
          labels: const ['Tetap', 'Mengecil', 'Sembunyi'],
          selected: c.onPause,
          onChanged: (v) => settings.update((x) => x.copyWith(onPause: v)),
        ),
        const SizedBox(height: 10),
        _switchRow('Saat lagu diganti', 'Tampilkan kartu sebentar ketika lagu berikutnya mulai.',
            c.flashOnChange, (v) => _change((x) => x.copyWith(flashOnChange: v))),
      ],
    ));
  }

  void _cardSheet() {
    _sheet('Kartu', (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VynoraSegmented<IslandCardMode>(
          values: IslandCardMode.values,
          labels: const ['Kartu', 'Ringkas'],
          selected: c.card,
          onChanged: (v) => settings.update((x) => x.copyWith(card: v)),
        ),
        const SizedBox(height: 12),
        Text(
          c.card == IslandCardMode.card
              ? 'Menampilkan sampul, judul, artis, dan tombol sebelumnya, putar/jeda, berikutnya.'
              : 'Hanya menampilkan sampul, judul, dan artis tanpa tombol.',
          style: const TextStyle(fontSize: 13, color: AppTheme.mutedGray, height: 1.3),
        ),
      ],
    ));
  }

  void _coverShapeSheet() {
    _sheet('Sampul', (c) => Column(children: [
      for (final e in const {
        IslandCoverShape.box: 'Kotak',
        IslandCoverShape.circle: 'Lingkaran',
        IslandCoverShape.soft: 'Membulat',
      }.entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(e.value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          trailing: c.coverShape == e.key
              ? const Icon(CupertinoIcons.checkmark_alt, color: AppTheme.vynoraAccent)
              : null,
          onTap: () => _change((x) => x.copyWith(coverShape: e.key)),
        ),
    ]));
  }

  void _positionSheet() {
    _sheet('Letak dan ukuran', (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Ukuran', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        VynoraSegmented<IslandSize>(
          values: IslandSize.values,
          labels: const ['Kecil', 'Sedang', 'Besar'],
          selected: c.size,
          onChanged: (v) => settings.update((x) => x.copyWith(size: v)),
        ),
        const SizedBox(height: 16),
        _sliderRow('Jarak dari atas', '${c.topDp.round()} dp', c.topDp, 0, 120,
            (v) => settings.update((x) => x.copyWith(topDp: v))),
      ],
    ));
  }

  void _touchSheet() {
    _sheet('Sentuhan', (c) => Column(children: [
      for (final e in const {
        IslandTouch.openCard: ('Buka kartu', 'Menampilkan kartu dengan kontrol pemutar.'),
        IslandTouch.openApp: ('Buka aplikasi', 'Langsung membuka Vynora.'),
        IslandTouch.playPause: ('Putar atau jeda', 'Mengetuk kapsul memutar atau menjeda lagu.'),
      }.entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(e.value.$1,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          subtitle: Text(e.value.$2,
              style: const TextStyle(fontSize: 13, color: AppTheme.mutedGray)),
          trailing: c.touch == e.key
              ? const Icon(CupertinoIcons.checkmark_alt, color: AppTheme.vynoraAccent)
              : null,
          onTap: () => _change((x) => x.copyWith(touch: e.key)),
        ),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text('Tekan lama kapsul selalu membuka aplikasi.',
            style: TextStyle(fontSize: 13, color: AppTheme.mutedGray)),
      ),
    ]));
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atur ulang Dynamic Island?'),
        content: const Text('Gaya, warna, ukuran, dan perilaku kembali ke bawaan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Atur ulang')),
        ],
      ),
    );
    if (ok == true) {
      HapticFeedback.mediumImpact();
      settings.reset();
    }
  }

  Future<void> _widgetSheet() async {
    final list = await bridge.listWidgets();
    if (!mounted) return;
    if (bridge.pluginMissing) {
      _snack('Kode Android belum dipasang. Lihat PASANG-DYNAMIC-ISLAND.md.');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppTheme.darkSlate,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tambah widget',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Aplikasi belum memiliki widget layar utama, atau versi Android perangkat ini belum mendukung pemasangan langsung.',
                    style: TextStyle(fontSize: 14, color: AppTheme.mutedGray, height: 1.35),
                  ),
                )
              else
                for (final w in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const VynoraIconTile(icon: CupertinoIcons.square_grid_3x2),
                    title: Text(w.label,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    trailing: const _Chip('Tambahkan'),
                    onTap: () async {
                      final ok = await bridge.pinWidget(w.className);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        _snack(ok
                            ? 'Konfirmasi pemasangan widget di layar.'
                            : 'Peluncur ponsel tidak mendukung pemasangan otomatis. Tambahkan lewat menu Widget di layar utama.');
                      }
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- pembantu

  BoxDecoration _groupDecoration() => BoxDecoration(
        color: const Color(0xFF1A1D20),
        borderRadius: BorderRadius.circular(24),
      );

  Widget _group(List<Widget> rows) => DecoratedBox(
        decoration: _groupDecoration(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                Divider(height: 1, indent: 68, color: Colors.white.withValues(alpha: 0.06)),
              rows[i],
            ],
          ]),
        ),
      );

  Widget _row(IconData icon, String title, String? subtitle, Widget? trailing,
          VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            VynoraIconTile(icon: icon),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w500)),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 13, height: 1.3, color: AppTheme.mutedGray)),
                ],
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing],
          ]),
        ),
      );

  Widget _chev({String? label}) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Text(label,
                style: const TextStyle(fontSize: 14, color: AppTheme.mutedGray)),
          ),
        const Icon(CupertinoIcons.chevron_forward, color: AppTheme.mutedGray),
      ]);
}

// ===========================================================================
// Komponen bersama

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 26, 8, 10),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.mutedGray)),
      );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16)),
        child: Text(text,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      );
}

/// Kotak pilihan bergambar kapsul + label + radio.
class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.selected,
    required this.label,
    required this.onTap,
    required this.child,
    this.compact = false,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool compact;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: compact ? 54 : 70,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.midnightBlack,
              borderRadius: BorderRadius.circular(compact ? 18 : 22),
              border: Border.all(
                  color: selected ? Colors.white : Colors.white.withValues(alpha: 0.10),
                  width: selected ? 2.5 : 1.5),
            ),
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
          const SizedBox(height: 8),
          Text(label,
              maxLines: 1,
              style: TextStyle(
                  fontSize: compact ? 13 : 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? Colors.white : Colors.transparent,
              border: Border.all(
                  color: selected ? Colors.white : AppTheme.mutedGray, width: 2),
            ),
            child: selected
                ? const Icon(CupertinoIcons.checkmark_alt, size: 16, color: Colors.black)
                : null,
          ),
        ]),
      );
}

/// Kapsul pratinjau; aturan gambar sama dengan overlay Android.
class IslandCapsuleView extends StatelessWidget {
  const IslandCapsuleView({
    super.key,
    required this.c,
    required this.a,
    required this.coverUrl,
    required this.playing,
    this.scale = 1,
    this.animate = true,
  });

  final IslandConfig c;
  final IslandAppearance a;
  final String? coverUrl;
  final bool playing;
  final double scale;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final shrink = playing == false && c.onPause == IslandOnPause.shrink && animate;
    final h = c.heightDp * scale;
    final w = (shrink ? c.heightDp + 14 : c.widthDp) * scale;
    final coverSize = h - 10 * scale;
    return Container(
      width: w,
      height: h,
      padding: EdgeInsets.only(left: 5 * scale, right: (shrink ? 5 : 14) * scale),
      decoration: BoxDecoration(
        color: a.bg2 == null ? a.bg : null,
        gradient: a.bg2 == null ? null : LinearGradient(colors: [a.bg, a.bg2!]),
        borderRadius: BorderRadius.circular(c.cornerDp * scale),
        border: Border.all(color: a.stroke),
        boxShadow: [
          if (c.glow > 0.05)
            BoxShadow(
              color: a.accent.withValues(alpha: 0.28 * c.glow),
              blurRadius: 18 * scale,
            ),
        ],
      ),
      child: Row(children: [
        _CoverThumb(url: coverUrl, size: coverSize, shape: c.coverShape),
        if (!shrink) ...[
          const Spacer(),
          Transform.scale(
            scale: scale,
            child: VynoraWaveform(playing: playing && animate, color: a.accent),
          ),
        ],
      ]),
    );
  }
}

class _CoverThumb extends StatelessWidget {
  const _CoverThumb({required this.url, required this.size, required this.shape});
  final String? url;
  final double size;
  final IslandCoverShape shape;

  @override
  Widget build(BuildContext context) {
    final r = switch (shape) {
      IslandCoverShape.circle => size / 2,
      IslandCoverShape.soft => size * 0.3,
      IslandCoverShape.box => size * 0.18,
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(r),
      child: SizedBox(
        width: size,
        height: size,
        child: (url == null || url!.isEmpty)
            ? DecoratedBox(
                decoration: const BoxDecoration(gradient: AppTheme.vynoraGradient),
                child: Icon(Icons.music_note_rounded,
                    size: size * 0.55, color: Colors.black.withValues(alpha: 0.6)),
              )
            : LoadImageCached(imageUrl: url!, fallbackUrl: url!, fit: BoxFit.cover),
      ),
    );
  }
}

class _CardPreview extends StatelessWidget {
  const _CardPreview({
    required this.c,
    required this.a,
    required this.coverUrl,
    required this.title,
    required this.artist,
    required this.playing,
  });

  final IslandConfig c;
  final IslandAppearance a;
  final String? coverUrl;
  final String title;
  final String artist;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final controls = c.card == IslandCardMode.card;
    return Container(
      width: 300,
      padding: EdgeInsets.fromLTRB(14, 14, 14, controls ? 8 : 14),
      decoration: BoxDecoration(
        color: a.bg2 == null ? a.bg : null,
        gradient: a.bg2 == null ? null : LinearGradient(colors: [a.bg, a.bg2!]),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: a.stroke),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          _CoverThumb(url: coverUrl, size: 56, shape: c.coverShape),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800, color: a.fg)),
              Text(artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5, color: a.fg.withValues(alpha: 0.7))),
            ]),
          ),
          VynoraWaveform(playing: playing && c.animate, color: a.accent),
        ]),
        if (controls)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(CupertinoIcons.backward_fill, size: 34, color: a.fg),
            const SizedBox(width: 18),
            Icon(playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                size: 40, color: a.fg),
            const SizedBox(width: 18),
            Icon(CupertinoIcons.forward_fill, size: 34, color: a.fg),
          ]),
      ]),
    );
  }
}
