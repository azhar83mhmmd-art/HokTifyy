import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_quick_video_encoder/flutter_quick_video_encoder.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import 'package:streambeats/screens/widgets/story_stats.dart';

/// Wrapped (statistik) dan Identity (gaya dengar) dalam satu mesin adegan.
class WrappedScreen extends StatefulWidget {
  const WrappedScreen({super.key, this.identity = false});
  final bool identity;

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends State<WrappedScreen>
    with SingleTickerProviderStateMixin {
  static const _sceneSec = 3;
  final _key = GlobalKey();
  late final _play = AnimationController(vsync: this);
  Summary? _s;
  int _days = 30;
  int? _still; // adegan diam untuk ekspor gambar
  double? _progress;
  bool _cancel = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cancel = true;
    _play.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await StoryStats.summary(_days);
    if (!mounted) return;
    setState(() => _s = s);
    _play.duration = Duration(seconds: _scenes(s).length * _sceneSec);
    _play.repeat();
  }

  /// Aturan tetap dari data dengar, bukan penilaian kepribadian asli.
  (String, String) _identityOf(Summary s) {
    if (s.nightSec > s.sec * .35) return ('THE NIGHT EXPLORER', 'Banyak mendengar larut malam');
    if (s.songs.first.sec > s.sec * .3) return ('THE DEEP LISTENER', 'Setia memutar lagu favorit');
    if (s.sec / 60 / _days >= 90) return ('THE MUSIC ADDICT', 'Mendengar sangat lama tiap hari');
    if (s.songs.length >= 15 && s.artists.length > s.songs.length * .6) {
      return ('THE SOUND EXPLORER', 'Sering mencoba artis berbeda');
    }
    return ('THE MELODY SEEKER', 'Seimbang antara favorit dan baru');
  }

  ImageProvider? _img(String url) {
    if (url.isEmpty) return null;
    if (url.startsWith('http')) return NetworkImage(url);
    return FileImage(File(url.startsWith('file:') ? Uri.parse(url).toFilePath() : url));
  }

  Widget _text(String v, double size, {double a = 1, FontWeight w = FontWeight.w800}) =>
      Text(v,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: size, height: 1.15, fontWeight: w, color: Colors.white.withValues(alpha: a)));

  Widget _cover(String url, double size) => ClipRRect(
        borderRadius: BorderRadius.circular(size * .12),
        child: Container(
          width: size,
          height: size,
          color: Colors.white12,
          child: _img(url) == null
              ? const Icon(Icons.music_note_rounded, color: Colors.white54)
              : Image(
                  image: _img(url)!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => const SizedBox()),
        ),
      );

  Widget _list(String title, List<Item> items, double p) => Column(children: [
        _text(title, 26),
        const SizedBox(height: 24),
        for (final (i, e) in items.take(5).indexed)
          Opacity(
            opacity: (p * 12 - i).clamp(0.0, 1.0),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                SizedBox(width: 28, child: _text('${i + 1}', 20, a: .6)),
                _cover(e.art, 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(e.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
      ]);

  Widget _hero(String label, String big, [double size = 76]) => Column(children: [
        _text(label, 18, a: .7, w: FontWeight.w600),
        const SizedBox(height: 14),
        _text(big, size),
      ]);

  /// Tiap adegan menerima progres lokal 0..1.
  List<Widget Function(double)> _scenes(Summary s) {
    if (s.songs.isEmpty) return [(_) => _hero('Belum ada data', 'Putar lagu dulu', 30)];
    final top = s.songs.first, artist = s.artists.first;
    int up(int v, double p) => (v * Curves.easeOutCubic.transform((p * 1.8).clamp(0.0, 1.0))).round();
    Widget song(String label, double p) => Column(children: [
          _text(label, 18, a: .7),
          const SizedBox(height: 20),
          Transform.scale(scale: .94 + .08 * p, child: _cover(top.art, 250)),
          const SizedBox(height: 20),
          _text(top.name, 26),
          _text(top.sub, 16, a: .75),
        ]);
    final closing = (double _) => _hero('MADE WITH VYNORA', widget.identity ? _identityOf(s).$1 : 'THIS WAS YOUR MUSIC JOURNEY', 34);
    if (widget.identity) {
      final id = _identityOf(s);
      return [
        (_) => _hero('VYNORA', 'MUSIC IDENTITY', 40),
        (p) => _hero(id.$2, id.$1, 46),
        if (s.genre != null) (_) => _hero('Genre teratas', s.genre!, 44),
        (p) => Column(children: [_cover(artist.art, 220), const SizedBox(height: 22), _hero('Artis favorit', artist.name, 34)]),
        (p) => song('Lagu favorit', p),
        closing,
      ];
    }
    return [
      (_) => _hero('VYNORA WRAPPED', _days == 365 ? 'YOUR YEAR IN MUSIC' : 'YOUR MUSIC RECAP', 46),
      (p) => _hero('Kamu mendengarkan', '${up(s.sec ~/ 60, p)}\nmenit'),
      (p) => _hero('${s.artists.length} artis, ${s.plays} putaran', '${up(s.songs.length, p)}\nlagu'),
      (p) => _list('Lagu teratas', s.songs, p),
      (p) => _list('Artis teratas', s.artists, p),
      if (s.genre != null) (_) => _hero('Genre favorit', s.genre!, 46),
      (p) => song('Paling sering diputar', p),
      closing,
    ];
  }

  /// Kartu ringkas untuk gambar (Story / Identity Card).
  Widget _card(Summary s) {
    if (s.songs.isEmpty) return _scenes(s).first(1);
    Widget row(String a, String b) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 92, child: Text(a, style: const TextStyle(color: Colors.white60, fontSize: 12))),
            Expanded(
                child: Text(b,
                    maxLines: 2,
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white24)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _text(widget.identity ? 'VYNORA IDENTITY' : 'VYNORA WRAPPED', 13, a: .7),
        const SizedBox(height: 16),
        _cover(s.songs.first.art, 150),
        const SizedBox(height: 16),
        _text(widget.identity ? _identityOf(s).$1 : '${s.sec ~/ 60} menit', 28),
        if (widget.identity) row('Gaya dengar', _identityOf(s).$2),
        row('Lagu favorit', s.songs.first.name),
        row('Artis favorit', s.artists.first.name),
        if (s.genre != null) row('Genre', s.genre!),
        if (!widget.identity) row('Total', '${s.songs.length} lagu, ${s.artists.length} artis'),
        if (!widget.identity && s.busiestDay != null) row('Hari teraktif', s.busiestDay!),
        row('Periode', '$_days hari terakhir'),
      ]),
    );
  }

  Widget _canvas(Summary s, double t) {
    final scenes = _scenes(s);
    final x = t * scenes.length;
    final i = x.floor().clamp(0, scenes.length - 1);
    final p = (x - i).clamp(0.0, 1.0);
    final fade = _still != null ? 1.0 : math.min(1.0, math.min(p, 1 - p) * 7);
    return SizedBox(
      width: 360,
      height: 640,
      child: CustomPaint(
        painter: _Backdrop(t),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Opacity(
            opacity: fade,
            child: Transform.translate(
              offset: Offset(0, _still != null ? 0 : 24 * (1 - fade)),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(width: 304, child: _still != null ? _card(s) : scenes[i](p)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<ui.Image> _grab() => (_key.currentContext!.findRenderObject() as RenderRepaintBoundary)
      .toImage(pixelRatio: 3); // 1080 x 1920

  Future<void> _precache(Summary s) async {
    for (final e in [...s.songs.take(5), ...s.artists.take(5)]) {
      final img = _img(e.art);
      if (img != null && mounted) await precacheImage(img, context, onError: (_, __) {});
    }
  }

  Future<void> _export({required bool video, required bool save}) async {
    final s = _s!;
    final messenger = ScaffoldMessenger.of(context);
    _cancel = false;
    _play.stop();
    setState(() => _progress = 0);
    try {
      await _precache(s);
      final path = '${Directory.systemTemp.path}/vynora_${DateTime.now().millisecondsSinceEpoch}.${video ? 'mp4' : 'png'}';
      if (video) {
        const fps = 20;
        final frames = _scenes(s).length * _sceneSec * fps;
        await FlutterQuickVideoEncoder.setup(
            width: 1080, height: 1920, fps: fps, videoBitrate: 6000000,
            profileLevel: ProfileLevel.any, audioChannels: 0, audioBitrate: 0,
            sampleRate: 0, filepath: path);
        try {
          for (var f = 0; f < frames && !_cancel && mounted; f++) {
            _play.value = f / frames;
            setState(() => _progress = f / frames);
            await WidgetsBinding.instance.endOfFrame;
            final img = await _grab();
            final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
            img.dispose();
            await FlutterQuickVideoEncoder.appendVideoFrame(data!.buffer.asUint8List());
          }
        } finally {
          await FlutterQuickVideoEncoder.finish();
        }
      } else {
        setState(() => _still = 0);
        await WidgetsBinding.instance.endOfFrame;
        final img = await _grab();
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        await File(path).writeAsBytes(data!.buffer.asUint8List(), flush: true);
      }
      if (_cancel || !mounted) return;
      if (save) {
        video ? await Gal.putVideo(path) : await Gal.putImage(path);
        messenger.showSnackBar(const SnackBar(content: Text('Tersimpan di galeri')));
      } else {
        await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Ekspor gagal: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _progress = null;
          _still = null;
        });
        _play.repeat();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final ready = s != null && s.songs.isNotEmpty && _progress == null;
    Widget button(String label, bool video, bool save) => FilledButton(
        onPressed: ready ? () => _export(video: video, save: save) : null, child: Text(label));
    return Scaffold(
      appBar: AppBar(title: Text(widget.identity ? 'Vynora Identity' : 'Vynora Wrapped')),
      body: SafeArea(
        child: Column(children: [
          Wrap(spacing: 8, children: [
            for (final (d, label) in const [(7, 'Mingguan'), (30, 'Bulanan'), (365, 'Tahunan')])
              ChoiceChip(
                label: Text(label),
                selected: _days == d,
                onSelected: _progress != null
                    ? null
                    : (_) {
                        _days = d;
                        _load();
                      },
              ),
          ]),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: s == null
                  ? const Center(child: CircularProgressIndicator())
                  : FittedBox(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: RepaintBoundary(
                          key: _key,
                          child: AnimatedBuilder(
                              animation: _play, builder: (_, __) => _canvas(s, _play.value)),
                        ),
                      ),
                    ),
            ),
          ),
          if (_progress != null) ...[
            LinearProgressIndicator(value: _progress),
            TextButton(onPressed: () => _cancel = true, child: const Text('Batalkan')),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              button('Bagikan video', true, false),
              button('Simpan video', true, true),
              button('Bagikan gambar', false, false),
              button('Simpan gambar', false, true),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Backdrop extends CustomPainter {
  _Backdrop(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final a = t * 2 * math.pi;
    canvas.drawRect(r, Paint()..color = const Color(0xFF0D0E12));
    for (final (i, color) in const [Color(0x66586FA8), Color(0x55477F86)].indexed) {
      final c = Alignment(math.cos(a + i * 3), math.sin(a + i * 3) * .8);
      canvas.drawRect(
          r,
          Paint()
            ..shader = RadialGradient(center: c, radius: 1.1, colors: [color, color.withAlpha(0)])
                .createShader(r));
    }
    for (var i = 0; i < 24; i++) {
      final y = (1 - (t * (2 + i % 3) + i * .137) % 1) * size.height;
      canvas.drawCircle(Offset((i * 97 % 360).toDouble(), y), 1.0 + i % 3 * .6,
          Paint()..color = Colors.white.withValues(alpha: .22));
    }
  }

  @override
  bool shouldRepaint(_Backdrop old) => old.t != t;
}
