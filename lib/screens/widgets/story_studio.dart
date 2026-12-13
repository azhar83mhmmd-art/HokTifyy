import 'package:streambeats/core/performance/performance_settings.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_quick_video_encoder/flutter_quick_video_encoder.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:streambeats/screens/widgets/story_stats.dart';
import 'package:streambeats/screens/widgets/streak_card.dart';
import 'package:streambeats/services/streak/streak_service.dart';
import 'package:streambeats/utils/load_image.dart';

void openStoryStudio(BuildContext context,
    {String? title, String? artist, String? artUrl}) {
  Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      builder: (_) =>
          StoryStudio(title: title, artist: artist, artUrl: artUrl)));
}

/// Pembuat gambar story 9:16 (1080x1920): lagu atau streak.
class StoryStudio extends StatefulWidget {
  const StoryStudio({super.key, this.title, this.artist, this.artUrl});
  final String? title, artist, artUrl;

  @override
  State<StoryStudio> createState() => _StoryStudioState();
}

class _StoryStudioState extends State<StoryStudio> {
  final _key = GlobalKey();
  final _caption = TextEditingController();
  final _lyric = TextEditingController();
  final _to = TextEditingController();
  late final _modes = [
    if (widget.title != null) ...['Tiket', 'Polaroid', 'Kartu', 'Piringan', 'Poster', 'Lirik', 'Untuk Kamu', 'Stiker'],
    'Rekap',
    'Streak',
  ];
  // nama: (warna, miring, putaran piringan per video)
  static const _moods = {
    'Netral': (Color(0xFF4A4F59), false, 3),
    'Galau': (Color(0xFF26364F), true, 1),
    'Semangat': (Color(0xFF8A3A16), false, 5),
    'Santai': (Color(0xFF1F5A4C), false, 2),
    'Malam': (Color(0xFF231B45), true, 2),
  };
  bool _italic = false;
  int _spin = 3, _days = 7;
  (int, List<String>, String)? _recap;
  File? _photo;
  Offset _pos = Offset.zero;
  double _scale = 1, _startScale = 1;
  double? _t; // posisi animasi saat render video

  Future<void> _loadRecap() async {
    final r = await StoryStats.recap(_days);
    if (mounted) setState(() => _recap = r);
  }

  @override
  void initState() {
    super.initState();
    _loadRecap();
  }

  Future<void> _pickPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1440);
    if (x != null && mounted) {
      setState(() {
        _photo = File(x.path);
        _pos = Offset.zero;
        _scale = 1;
      });
    }
  }

  /// Video 15 detik tanpa suara, 720x1280 atau 1080x1920 (pengaturan Performa).
  Future<void> _video() async {
    await PerformanceSettings.instance.ensureLoaded();
    final vh = PerformanceSettings.instance.sharedVideoHeight.value >= 1080
        ? 1080
        : 720;
    final vw = vh == 1080 ? 1080 : 720;
    final vHeight = vh == 1080 ? 1920 : 1280;
    if (!mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    const fps = 15, frames = fps * 15;
    try {
      final path = '${Directory.systemTemp.path}/vynora_story.mp4';
      await FlutterQuickVideoEncoder.setup(
        width: vw,
        height: vHeight,
        fps: fps,
        videoBitrate: vw == 1080 ? 6000000 : 3000000,
        profileLevel: ProfileLevel.any,
        audioChannels: 0,
        audioBitrate: 0,
        sampleRate: 0,
        filepath: path,
      );
      for (var i = 0; i < frames; i++) {
        if (!mounted) return;
        setState(() => _t = i / frames);
        await WidgetsBinding.instance.endOfFrame;
        final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: vw / b.size.width);
        final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        img.dispose();
        await FlutterQuickVideoEncoder.appendVideoFrame(data!.buffer.asUint8List());
      }
      await FlutterQuickVideoEncoder.finish();
      await SharePlus.instance
          .share(ShareParams(files: [XFile(path, mimeType: 'video/mp4')]));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Gagal membuat video')));
    } finally {
      if (mounted) setState(() { _busy = false; _t = null; });
    }
  }
  late String _mode = _modes.first;
  Color _tint = const Color(0xFF4A4F59);
  bool _busy = false;

  @override
  void dispose() {
    _caption.dispose();
    _lyric.dispose();
    _to.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1080 / b.size.width);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      final f = File('${Directory.systemTemp.path}/vynora_story.png');
      await f.writeAsBytes(data!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(
          ShareParams(files: [XFile(f.path, mimeType: 'image/png')]));
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Gagal membagikan gambar')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _text(String v, double size, {FontWeight w = FontWeight.w800, double a = 1}) =>
      Text(v,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: size,
              height: 1.2,
              fontStyle: _italic ? FontStyle.italic : FontStyle.normal,
              fontWeight: w,
              color: Colors.white.withValues(alpha: a)));

  Widget _art(double size, double radius) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.square(
          dimension: size,
          child: LoadImageCached(
              imageUrl: widget.artUrl ?? '',
              fallbackUrl: widget.artUrl ?? '',
              fit: BoxFit.cover),
        ),
      );

  // Kanvas tetap 360x640 supaya hasilnya sama di semua ukuran layar.
  Widget _canvas() {
    final s = StreakService.instance.state.value;
    final song = [
      _text(widget.title ?? '', 26),
      const SizedBox(height: 6),
      _text(widget.artist ?? '', 16, w: FontWeight.w500, a: .75),
    ];
    final body = switch (_mode) {
      'Tiket' => <Widget>[_ticket()],
      'Polaroid' => <Widget>[
          Transform.rotate(
            angle: -.05 + .02 * math.sin((_t ?? 0) * 4 * math.pi),
            child: Container(
              width: 270,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
              decoration: const BoxDecoration(
                  color: Color(0xFFF7F4EE),
                  boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 28, offset: Offset(0, 14))]),
              child: Column(children: [
                _art(242, 2),
                const SizedBox(height: 14),
                _ink(widget.title ?? '', 21),
                _ink(widget.artist ?? '', 14, w: FontWeight.w500),
              ]),
            ),
          ),
        ],
      'Kartu' => <Widget>[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white24),
            ),
            child: Column(children: [_art(250, 20), const SizedBox(height: 18), ...song]),
          ),
        ],
      'Piringan' => <Widget>[
          Container(
            width: 300,
            height: 300,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Color(0xFF222222), Color(0xFF050505), Color(0xFF1C1C1C), Color(0xFF080808)],
                stops: [.55, .70, .85, 1],
              ),
            ),
            child: Transform.rotate(
                angle: (_t ?? 0) * _spin * 2 * math.pi, child: _art(170, 85)),
          ),
          const SizedBox(height: 30),
          ...song,
        ],
      'Poster' => <Widget>[_art(312, 6), const SizedBox(height: 24), ...song],
      'Lirik' => <Widget>[
          _art(96, 18),
          const SizedBox(height: 24),
          for (final (i, line) in _lines.indexed)
            Opacity(
              opacity: _t == null ? 1 : (_t! * 6 - i).clamp(0.0, 1.0),
              child: Padding(
                  padding: const EdgeInsets.only(bottom: 10), child: _text(line, 25)),
            ),
          const SizedBox(height: 14),
          _text('${widget.title}, ${widget.artist ?? ''}', 13, a: .7),
        ],
      'Untuk Kamu' => <Widget>[
          _text('Untuk ${_to.text.isEmpty ? 'kamu' : _to.text}', 30),
          const SizedBox(height: 22),
          _art(230, 24),
          const SizedBox(height: 20),
          ...song,
        ],
      'Stiker' => <Widget>[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xB31B1C21),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white30)),
            child: Row(children: [
              _art(68, 14),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _text('Sedang diputar', 11, a: .65),
                  _text(widget.title ?? '', 17),
                  _text(widget.artist ?? '', 12, a: .75),
                ]),
              ),
            ]),
          ),
        ],
      'Rekap' => <Widget>[
          _text(_days == 7 ? 'Rekap 7 hari' : 'Rekap 30 hari', 18, a: .75),
          _text('${_recap?.$1 ?? 0} menit', 48),
          _text('Artis teratas: ${_recap?.$3 ?? '-'}', 15, a: .8),
          const SizedBox(height: 24),
          for (final (i, t) in (_recap?.$2 ?? <String>[]).indexed)
            Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _text('${i + 1}. $t', 19)),
        ],
      _ => <Widget>[
          FlameIcon(tier: s.tier, size: 240, lit: s.count > 0 && !s.atRisk, animate: false),
          _text('${s.count}', 96),
          _text('hari berturut-turut', 20, w: FontWeight.w600),
          const SizedBox(height: 8),
          _text('Api ${s.tier.name}', 16, a: .7),
        ],
    };
    final sticker = _mode == 'Stiker';
    if (sticker) return SizedBox(width: 320, child: body.first);
    Widget content = Column(mainAxisSize: MainAxisSize.min, children: body);
    if (_photo != null) {
      content = Transform.translate(
          offset: _pos, child: Transform.scale(scale: _scale, child: content));
    }
    final art = widget.artUrl;
    return SizedBox(
      width: 360,
      height: 640,
      child: ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: _tint),
          if (_photo != null)
            Image.file(_photo!, fit: BoxFit.cover)
          else if (art != null)
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 36, sigmaY: 36),
              child: Transform.scale(
                scale: 1.25 + .08 * math.sin((_t ?? 0) * math.pi),
                child: LoadImageCached(imageUrl: art, fallbackUrl: art, fit: BoxFit.cover),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  _tint.withValues(alpha: _photo == null ? .55 : .15),
                  Colors.black.withValues(alpha: _photo == null ? .82 : .55),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
            child: Column(children: [
              Expanded(
                child: Center(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(width: 312, child: content)),
                ),
              ),
              if (_t != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < 32; i++)
                      Container(
                        width: 4,
                        height: 6 + 24 * math.sin(_t! * 90 + i * .7).abs(),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                            color: Colors.white70, borderRadius: BorderRadius.circular(4)),
                      ),
                  ]),
                ),
              if (_caption.text.trim().isNotEmpty) ...[
                _text(_caption.text.trim(), 17, w: FontWeight.w600),
                const SizedBox(height: 14),
              ],
              _text('Vynora', 14, a: .65),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _ink(String v, double size, {FontWeight w = FontWeight.w800}) => Text(v,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: size, fontWeight: w, color: const Color(0xFF17181C)));

  /// Tiket konser: lagu jadi "acara", dengan garis sobek dan barcode.
  Widget _ticket() {
    final now = DateTime.now();
    final seed = '${widget.title ?? ''}v';
    return Container(
      width: 286,
      decoration: BoxDecoration(
          color: const Color(0xFFF7F4EE), borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Padding(padding: const EdgeInsets.all(14), child: _art(258, 10)),
        _ink(widget.title ?? '', 22),
        _ink(widget.artist ?? '', 14, w: FontWeight.w500),
        const SizedBox(height: 14),
        Row(children: [
          for (var i = 0; i < 26; i++)
            Expanded(
                child: Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    color: const Color(0x5517181C))),
        ]),
        const SizedBox(height: 12),
        _ink('TIKET DENGAR  ${now.day}/${now.month}/${now.year}', 12),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 48; i++)
            Container(
              width: 1.0 + (seed.codeUnitAt(i % seed.length) + i) % 3,
              height: 34,
              margin: const EdgeInsets.only(right: 2),
              color: const Color(0xFF17181C),
            ),
        ]),
        const SizedBox(height: 16),
      ]),
    );
  }

  List<String> get _lines => _lyric.text
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .take(4)
      .toList();

  static const _icons = {
    'Tiket': Icons.confirmation_number_rounded,
    'Polaroid': Icons.photo_rounded,
    'Kartu': Icons.crop_portrait_rounded,
    'Piringan': Icons.album_rounded,
    'Poster': Icons.image_rounded,
    'Lirik': Icons.format_quote_rounded,
    'Untuk Kamu': Icons.favorite_rounded,
    'Stiker': Icons.sticky_note_2_rounded,
    'Rekap': Icons.bar_chart_rounded,
    'Streak': Icons.local_fire_department_rounded,
  };

  Widget _glass({required Widget child, required bool on, required VoidCallback tap}) =>
      Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            tap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: on ? .20 : .06),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: on ? .7 : .12)),
            ),
            child: child,
          ),
        ),
      );

  Widget _strip(List<Widget> c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 6, 10),
        child: Row(children: c),
      );

  Widget _field(TextEditingController c, String hint, int lines) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: TextField(
          controller: c,
          minLines: 1,
          maxLines: lines,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: Colors.white.withValues(alpha: .07),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
      );

  Widget _controls() => Column(mainAxisSize: MainAxisSize.min, children: [
        _strip([
          for (final m in _modes)
            _glass(
              on: m == _mode,
              tap: () => setState(() {
                _mode = m;
                _pos = Offset.zero;
                _scale = 1;
              }),
              child: Column(children: [
                Icon(_icons[m], size: 22),
                const SizedBox(height: 4),
                Text(m, style: const TextStyle(fontSize: 12)),
              ]),
            ),
        ]),
        if (_mode != 'Stiker')
          _strip([
            _glass(
              on: _photo != null,
              tap: _photo == null ? _pickPhoto : () => setState(() => _photo = null),
              child: Text(_photo == null ? 'Pilih foto' : 'Hapus foto'),
            ),
            for (final e in _moods.entries)
              _glass(
                on: _tint == e.value.$1,
                tap: () => setState(() { _tint = e.value.$1; _italic = e.value.$2; _spin = e.value.$3; }),
                child: Row(children: [
                  CircleAvatar(radius: 8, backgroundColor: e.value.$1),
                  const SizedBox(width: 8),
                  Text(e.key),
                ]),
              ),
          ]),
        if (_mode == 'Rekap')
          _strip([
            for (final d in [7, 30])
              _glass(
                on: _days == d,
                tap: () {
                  _days = d;
                  _loadRecap();
                },
                child: Text('$d hari'),
              ),
          ]),
        if (_mode == 'Lirik') _field(_lyric, 'Tempel 1-4 baris lirik', 4),
        if (_mode == 'Untuk Kamu') _field(_to, 'Nama penerima', 1),
        if (_mode != 'Stiker') _field(_caption, 'Tulis pesan atau caption', 2),
      ]);

  Widget _actions() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: _busy ? null : _share,
              icon: const Icon(Icons.image_rounded),
              label: const Text('Bagikan gambar'),
            ),
          ),
          if (_mode != 'Stiker') ...[
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: _busy ? null : _video,
                icon: const Icon(Icons.movie_rounded),
                label: Text(_t == null ? 'Buat video' : '${(_t! * 100).round()}%'),
              ),
            ),
          ],
        ]),
      );

  Widget _preview() => Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(builder: (context, box) {
          // Geseran jari dikonversi ke koordinat kanvas 360x640.
          final k = math.max(.1, math.min(box.maxWidth / 360, box.maxHeight / 640));
          return GestureDetector(
            onScaleStart: (_) => _startScale = _scale,
            onScaleUpdate: (d) {
              if (_photo == null || _busy) return;
              setState(() {
                _pos += d.focalPointDelta / k;
                _scale = (_startScale * d.scale).clamp(.4, 1.6);
              });
            },
            child: Center(
              child: FittedBox(
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    // Sudut bulat hanya di pratinjau, hasil tetap penuh.
                    child: RepaintBoundary(key: _key, child: _canvas()),
                  ),
                ),
              ),
            ),
          );
        }),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buat Story')),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth > box.maxHeight && box.maxWidth > 560;
          final panel = AbsorbPointer(
            absorbing: _busy,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: SingleChildScrollView(child: _controls())),
              _actions(),
            ]),
          );
          if (wide) {
            return Row(children: [
              Expanded(child: _preview()),
              SizedBox(width: math.min(400, box.maxWidth * .52), child: panel),
            ]);
          }
          return Column(children: [
            Expanded(child: _preview()),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * .52),
              child: panel,
            ),
          ]);
        }),
      ),
    );
  }
}
