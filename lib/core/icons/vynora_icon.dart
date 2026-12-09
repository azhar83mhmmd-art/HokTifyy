// Vynora Icon System
// Pengganti drop-in untuk widget `Icon` bawaan Flutter.
// Ikon digambar sendiri sebagai vektor (path SVG-style, grid 24x24) lewat
// CustomPainter, jadi tampilannya sama sekali beda dari Material/MingCute/
// FontAwesome. IconData yang belum dipetakan otomatis jatuh balik ke ikon asli.
//
// Cara pakai di file layar:
//   import 'package:flutter/material.dart' hide Icon;
//   import 'package:streambeats/core/icons/vynora_icon.dart';
// Semua `Icon(...)` di file itu otomatis memakai ikon Vynora.
import 'package:flutter/material.dart' as m;
import 'package:flutter/material.dart' hide Icon;
import 'package:iconsx_plus/iconsx_plus.dart';

/// Satu gambar ikon: path outline (stroke) dan/atau path isi (fill).
class VGlyph {
  final String stroke; // path garis
  final String fill; // path terisi
  final double width; // ketebalan garis (grid 24)
  const VGlyph({this.stroke = '', this.fill = '', this.width = 1.9});
}

/// Parser path SVG mini: M L H V C Q Z (absolut) + O (lingkaran: O cx cy r).
Path _parse(String d) {
  final path = Path();
  final t = d.trim().split(RegExp(r'[\s,]+'));
  var i = 0;
  double n() => double.parse(t[i++]);
  double cx = 0, cy = 0;
  String cmd = 'M';
  while (i < t.length) {
    final s = t[i];
    if (RegExp(r'^[MLHVCQZO]$').hasMatch(s)) {
      cmd = s;
      i++;
      if (cmd == 'Z') {
        path.close();
        continue;
      }
    }
    switch (cmd) {
      case 'M':
        cx = n();
        cy = n();
        path.moveTo(cx, cy);
        cmd = 'L';
        break;
      case 'L':
        cx = n();
        cy = n();
        path.lineTo(cx, cy);
        break;
      case 'H':
        cx = n();
        path.lineTo(cx, cy);
        break;
      case 'V':
        cy = n();
        path.lineTo(cx, cy);
        break;
      case 'C':
        final x1 = n(), y1 = n(), x2 = n(), y2 = n();
        cx = n();
        cy = n();
        path.cubicTo(x1, y1, x2, y2, cx, cy);
        break;
      case 'Q':
        final x1 = n(), y1 = n();
        cx = n();
        cy = n();
        path.quadraticBezierTo(x1, y1, cx, cy);
        break;
      case 'O':
        final ox = n(), oy = n(), r = n();
        path.addOval(Rect.fromCircle(center: Offset(ox, oy), radius: r));
        break;
    }
  }
  return path;
}

class _GlyphPainter extends CustomPainter {
  final VGlyph g;
  final Color color;
  final double scaleWidth;
  _GlyphPainter(this.g, this.color, this.scaleWidth);

  static final Map<String, Path> _cache = {};
  Path _p(String d) => _cache.putIfAbsent(d, () => _parse(d));

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24.0;
    canvas.save();
    canvas.scale(k);
    if (g.fill.isNotEmpty) {
      canvas.drawPath(
          _p(g.fill),
          Paint()
            ..style = PaintingStyle.fill
            ..isAntiAlias = true
            ..color = color);
    }
    if (g.stroke.isNotEmpty) {
      canvas.drawPath(
          _p(g.stroke),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = g.width * scaleWidth
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true
            ..color = color);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter o) =>
      o.g != g || o.color != color || o.scaleWidth != scaleWidth;
}

// ---------------------------------------------------------------------------
// Koleksi glyph (grid 24x24)
// ---------------------------------------------------------------------------
class VG {
  VG._();
  static const home = VGlyph(
      stroke: 'M 4 10.5 L 12 4 L 20 10.5 V 19 Q 20 20 19 20 H 15 V 14 H 9 V 20 H 5 Q 4 20 4 19 Z');
  static const homeFill = VGlyph(
      fill: 'M 3.6 10.3 L 12 3.4 L 20.4 10.3 V 19 Q 20.4 20.6 18.8 20.6 H 15.4 V 14.4 H 8.6 V 20.6 H 5.2 Q 3.6 20.6 3.6 19 Z');
  static const search = VGlyph(
      stroke: 'O 10.5 10.5 6.2 M 15.2 15.2 L 20 20');
  static const searchFill = VGlyph(
      stroke: 'O 10.5 10.5 6.2 M 15.2 15.2 L 20 20', width: 2.6);
  static const music = VGlyph(
      stroke: 'M 9 18 V 5 L 19 3 V 16 O 6.5 18 2.5 O 16.5 16 2.5');
  static const musicFill = VGlyph(
      fill: 'M 9 18 V 5 L 19 3 V 16 Z O 6.5 18 3 O 16.5 16 3',
      stroke: 'M 9 18 V 5 L 19 3 V 16', width: 1.6);
  static const settings = VGlyph(
      stroke:
          'M 4 7 H 14 M 18 7 H 20 M 4 17 H 6 M 10 17 H 20 O 16 7 2 O 8 17 2');
  static const play = VGlyph(
      fill: 'M 8 5.2 Q 8 4 9.1 4.6 L 19 11 Q 20 12 19 13 L 9.1 19.4 Q 8 20 8 18.8 Z');
  static const pause = VGlyph(
      fill: 'M 7 5.5 Q 7 4.5 8 4.5 H 9.5 Q 10.5 4.5 10.5 5.5 V 18.5 Q 10.5 19.5 9.5 19.5 H 8 Q 7 19.5 7 18.5 Z '
          'M 13.5 5.5 Q 13.5 4.5 14.5 4.5 H 16 Q 17 4.5 17 5.5 V 18.5 Q 17 19.5 16 19.5 H 14.5 Q 13.5 19.5 13.5 18.5 Z');
  static const next = VGlyph(
      fill: 'M 5 6 Q 5 5 6 5.6 L 14 11 Q 15 12 14 13 L 6 18.4 Q 5 19 5 18 Z M 17 5.5 H 18.4 Q 19 5.5 19 6.1 V 17.9 Q 19 18.5 18.4 18.5 H 17 Q 16.4 18.5 16.4 17.9 V 6.1 Q 16.4 5.5 17 5.5 Z');
  static const prev = VGlyph(
      fill: 'M 19 6 Q 19 5 18 5.6 L 10 11 Q 9 12 10 13 L 18 18.4 Q 19 19 19 18 Z M 7 5.5 H 5.6 Q 5 5.5 5 6.1 V 17.9 Q 5 18.5 5.6 18.5 H 7 Q 7.6 18.5 7.6 17.9 V 6.1 Q 7.6 5.5 7 5.5 Z');
  static const shuffle = VGlyph(
      stroke:
          'M 3 7 H 6.5 Q 9 7 10.5 9.5 L 13.5 14.5 Q 15 17 17.5 17 H 21 M 18 14 L 21 17 L 18 20 M 3 17 H 6.5 Q 8.5 17 9.8 15.4 M 14.2 8.6 Q 15.5 7 17.5 7 H 21 M 18 4 L 21 7 L 18 10');
  static const repeat = VGlyph(
      stroke:
          'M 4 11 V 10 Q 4 7 7 7 H 20 M 17 4 L 20 7 L 17 10 M 20 13 V 14 Q 20 17 17 17 H 4 M 7 14 L 4 17 L 7 20');
  static const repeatOne = VGlyph(
      stroke:
          'M 4 11 V 10 Q 4 7 7 7 H 20 M 17 4 L 20 7 L 17 10 M 20 13 V 14 Q 20 17 17 17 H 4 M 7 14 L 4 17 L 7 20 M 11 10.5 L 12.5 9.5 V 14.5');
  static const chevronDown = VGlyph(stroke: 'M 6 9.5 L 12 15.5 L 18 9.5', width: 2.2);
  static const chevronRight = VGlyph(stroke: 'M 9.5 6 L 15.5 12 L 9.5 18', width: 2.2);
  static const back = VGlyph(stroke: 'M 19 12 H 5 M 11 6 L 5 12 L 11 18', width: 2.1);
  static const dropDown = VGlyph(fill: 'M 7 10 H 17 L 12 15.5 Z');
  static const moreV = VGlyph(fill: 'O 12 5.5 1.7 O 12 12 1.7 O 12 18.5 1.7');
  static const moreH = VGlyph(fill: 'O 5.5 12 1.7 O 12 12 1.7 O 18.5 12 1.7');
  static const menu = VGlyph(stroke: 'M 4 7 H 20 M 4 12 H 14 M 4 17 H 20', width: 2.1);
  static const bell = VGlyph(
      stroke:
          'M 6 17 V 11 Q 6 5.5 12 5.5 Q 18 5.5 18 11 V 17 L 19.5 18.5 H 4.5 Z M 10 21 H 14');
  static const timer = VGlyph(
      stroke: 'O 12 13.5 7.2 M 12 13.5 V 9.5 M 9.5 3 H 14.5 M 18 6.5 L 19.2 5.3');
  static const filter = VGlyph(
      stroke: 'M 4 6 H 20 L 14 13 V 19 L 10 17 V 13 Z');
  static const eq = VGlyph(
      stroke: 'M 5 10 V 14 M 9 6 V 18 M 13 3.5 V 20.5 M 17 8 V 16 M 21 11 V 13', width: 2.1);
  static const alarm = VGlyph(
      stroke: 'O 12 13 7 M 12 9.5 V 13 L 14.5 14.5 M 4 6 L 7 3.5 M 20 6 L 17 3.5');
  static const speed = VGlyph(
      stroke: 'M 12 14 L 16 8.5 M 3.5 15 Q 3.5 6 12 6 Q 20.5 6 20.5 15');
  static const list = VGlyph(
      stroke: 'M 4 7 H 14 M 4 12 H 14 M 4 17 H 10 M 17 15.5 V 9 L 21 8 V 13.5 O 15.5 16 1.5 O 19.5 14.5 1.5');
  static const external = VGlyph(
      stroke: 'M 13 4 H 20 V 11 M 20 4 L 11 13 M 18 14 V 18 Q 18 20 16 20 H 6 Q 4 20 4 18 V 8 Q 4 6 6 6 H 10');
  static const replay10 = VGlyph(
      stroke: 'M 5 12 Q 5 5.5 12 5.5 Q 19 5.5 19 12 Q 19 18.5 12 18.5 M 5 5 V 9.5 H 9.5 M 9.5 11 V 16 M 12.5 11 H 15 V 16 H 12.5 Z',
      width: 1.7);
  static const forward10 = VGlyph(
      stroke: 'M 19 12 Q 19 5.5 12 5.5 Q 5 5.5 5 12 Q 5 18.5 12 18.5 M 19 5 V 9.5 H 14.5 M 9.5 11 V 16 M 12.5 11 H 15 V 16 H 12.5 Z',
      width: 1.7);
  static const volDown = VGlyph(
      stroke: 'M 4 10 H 7 L 12 6 V 18 L 7 14 H 4 Z M 15.5 9.5 Q 17.5 12 15.5 14.5');
  static const volUp = VGlyph(
      stroke: 'M 4 10 H 7 L 12 6 V 18 L 7 14 H 4 Z M 15.5 9.5 Q 17.5 12 15.5 14.5 M 18 7 Q 21.5 12 18 17');
  static const person = VGlyph(
      stroke: 'O 12 8.5 3.8 M 4.5 20 Q 4.5 14.5 12 14.5 Q 19.5 14.5 19.5 20');
  static const palette = VGlyph(
      stroke: 'M 12 3.5 Q 3.5 4 3.5 12 Q 3.5 20 11 20 Q 13.5 20 13.5 17.5 Q 13.5 15.5 15.5 15.5 H 17 Q 20.5 15.5 20.5 11.5 Q 20.5 3.5 12 3.5 Z M 8 11 O 8 11 0.4 M 12 8 O 12 8 0.4 M 16 11 O 16 11 0.4');
  static const chart = VGlyph(
      stroke: 'M 5 20 V 12 M 10 20 V 5 M 15 20 V 9 M 20 20 V 14', width: 2.6);
  static const download = VGlyph(
      stroke: 'M 12 4 V 15 M 7 10.5 L 12 15.5 L 17 10.5 M 5 20 H 19', width: 2.1);
  static const globe = VGlyph(
      stroke: 'O 12 12 8.5 M 3.5 12 H 20.5 M 12 3.5 Q 7.5 12 12 20.5 Q 16.5 12 12 3.5');
  static const plugin = VGlyph(
      stroke: 'M 9 4 V 8 M 15 4 V 8 M 6 8 H 18 V 13 Q 18 17 14 17 H 10 Q 6 17 6 13 Z M 12 17 V 21');
  static const folder = VGlyph(
      stroke: 'M 3.5 7 Q 3.5 5.5 5 5.5 H 9.5 L 12 8 H 19 Q 20.5 8 20.5 9.5 V 17 Q 20.5 18.5 19 18.5 H 5 Q 3.5 18.5 3.5 17 Z');
  static const display = VGlyph(
      stroke: 'M 4 6 Q 4 5 5 5 H 19 Q 20 5 20 6 V 15 Q 20 16 19 16 H 5 Q 4 16 4 15 Z M 9 20 H 15 M 12 16 V 20');
  static const coin = VGlyph(
      stroke: 'O 12 12 8.5 M 12 7.5 V 16.5 M 14.5 9.5 H 11 Q 9.5 9.5 9.5 11 Q 9.5 12.5 11 12.5 H 13 Q 14.5 12.5 14.5 14 Q 14.5 15.5 13 15.5 H 9.5');
  static const lock = VGlyph(
      stroke: 'M 6.5 11 H 17.5 Q 18.5 11 18.5 12 V 19 Q 18.5 20 17.5 20 H 6.5 Q 5.5 20 5.5 19 V 12 Q 5.5 11 6.5 11 Z M 8.5 11 V 8 Q 8.5 4.5 12 4.5 Q 15.5 4.5 15.5 8 V 11');
  static const share = VGlyph(
      stroke: 'M 12 15 V 4 M 8 8 L 12 4 L 16 8 M 5 13 V 18 Q 5 20 7 20 H 17 Q 19 20 19 18 V 13', width: 2.0);
  static const close = VGlyph(stroke: 'M 6 6 L 18 18 M 18 6 L 6 18', width: 2.2);
  static const check = VGlyph(stroke: 'M 5 12.5 L 10 17.5 L 19 7', width: 2.3);
  static const warning = VGlyph(
      stroke: 'M 12 4 L 21 19.5 H 3 Z M 12 10 V 14 M 12 16.7 V 16.8');
  static const wifiOff = VGlyph(
      stroke: 'M 3 9 Q 12 2 21 9 M 6 12.5 Q 12 8 18 12.5 M 9 16 Q 12 14 15 16 M 12 19.5 V 19.6 M 4 4 L 20 20');
  static const refresh = VGlyph(
      stroke: 'M 19.5 12 Q 19.5 5 12 5 Q 5 5 5 12 Q 5 19 12 19 Q 17 19 19 15 M 19.5 4.5 V 9.5 H 14.5');
  static const plus = VGlyph(stroke: 'M 12 5 V 19 M 5 12 H 19', width: 2.2);
  static const cell = VGlyph(
      stroke: 'M 12 12 V 21 M 8.5 8.5 Q 6.5 12 8.5 15.5 M 15.5 8.5 Q 17.5 12 15.5 15.5 M 5.5 5.5 Q 2 12 5.5 18.5 M 18.5 5.5 Q 22 12 18.5 18.5 O 12 11 1.4');
  static const flower = VGlyph(
      stroke: 'O 12 12 2.2 O 12 6.2 2.6 O 12 17.8 2.6 O 6.2 12 2.6 O 17.8 12 2.6');
  static const github = VGlyph(
      stroke: 'M 9 19 Q 4 20.5 3.5 15.5 M 9 19 V 16 Q 9 14.5 9.5 14 Q 5.5 13.5 5.5 9.5 Q 5.5 8 6.5 7 Q 6 5.5 6.8 4.2 Q 8.5 4.2 9.8 5.2 Q 12 4.7 14.2 5.2 Q 15.5 4.2 17.2 4.2 Q 18 5.5 17.5 7 Q 18.5 8 18.5 9.5 Q 18.5 13.5 14.5 14 Q 15 14.5 15 16 V 19');
}

String _k(IconData d) => '${d.fontFamily}|${d.fontPackage}|${d.codePoint}';

/// Peta IconData (font|paket|codePoint) -> glyph.
final Map<String, VGlyph> _map = () {
  final r = <String, VGlyph>{};
  void a(IconData d, VGlyph g) => r[_k(d)] = g;
  // Navigasi
  a(MingCute.home_4_line, VG.home);
  a(MingCute.home_4_fill, VG.homeFill);
  a(MingCute.search_2_line, VG.search);
  a(MingCute.search_2_fill, VG.searchFill);
  a(MingCute.music_2_line, VG.music);
  a(MingCute.music_2_fill, VG.musicFill);
  a(MingCute.settings_6_line, VG.settings);
  a(MingCute.settings_6_fill, VG.settings);
  a(MingCute.settings_3_line, VG.settings);
  // Transport
  a(FontAwesome.play_solid, VG.play);
  a(MingCute.play_fill, VG.play);
  a(FontAwesome.pause_solid, VG.pause);
  a(MingCute.skip_forward_fill, VG.next);
  a(FontAwesome.forward_step_solid, VG.next);
  a(MingCute.skip_previous_fill, VG.prev);
  a(FontAwesome.backward_step_solid, VG.prev);
  a(MingCute.shuffle_2_fill, VG.shuffle);
  a(MingCute.repeat_line, VG.repeat);
  a(MingCute.repeat_fill, VG.repeat);
  a(MingCute.repeat_one_line, VG.repeatOne);
  a(FontAwesome.rotate_right_solid, VG.refresh);
  a(FontAwesome.plus_solid, VG.plus);
  // Header / utilitas
  a(MingCute.notification_line, VG.bell);
  a(MingCute.stopwatch_line, VG.timer);
  a(MingCute.filter_line, VG.filter);
  a(MingCute.alarm_1_line, VG.alarm);
  a(MingCute.align_center_line, VG.list);
  a(MingCute.list_check_3_line, VG.list);
  a(MingCute.external_link_line, VG.external);
  a(MingCute.more_2_fill, VG.moreV);
  a(MingCute.flower_4_fill, VG.flower);
  a(MingCute.warning_line, VG.warning);
  a(MingCute.wifi_off_line, VG.wifiOff);
  a(MingCute.plugin_2_line, VG.plugin);
  // Pengaturan
  a(MingCute.palette_line, VG.palette);
  a(MingCute.chart_bar_fill, VG.chart);
  a(MingCute.plugin_2_fill, VG.plugin);
  a(MingCute.download_3_fill, VG.download);
  a(MingCute.folder_download_fill, VG.folder);
  a(MingCute.music_2_fill, VG.musicFill);
  a(MingCute.display_fill, VG.display);
  a(MingCute.globe_fill, VG.globe);
  a(MingCute.coin_2_fill, VG.coin);
  a(MingCute.github_fill, VG.github);
  // Material bawaan
  a(Icons.keyboard_arrow_down_rounded, VG.chevronDown);
  a(Icons.chevron_right_rounded, VG.chevronRight);
  a(Icons.arrow_back_rounded, VG.back);
  a(Icons.arrow_drop_down_rounded, VG.dropDown);
  a(Icons.more_vert_rounded, VG.moreV);
  a(Icons.menu_rounded, VG.menu);
  a(Icons.play_arrow_rounded, VG.play);
  a(Icons.replay_10_rounded, VG.replay10);
  a(Icons.forward_10_rounded, VG.forward10);
  a(Icons.volume_down_rounded, VG.volDown);
  a(Icons.volume_up_rounded, VG.volUp);
  a(Icons.graphic_eq_rounded, VG.eq);
  a(Icons.speed_rounded, VG.speed);
  a(Icons.offline_pin_rounded, VG.check);
  a(Icons.person, VG.person);
  a(Icons.check_rounded, VG.check);
  a(Icons.lock_outline_rounded, VG.lock);
  a(Icons.ios_share_rounded, VG.share);
  a(Icons.close_rounded, VG.close);
  a(Icons.cell_tower_rounded, VG.cell);
  return r;
}();

/// Drop-in pengganti [m.Icon]. Parameter yang dipakai di proyek sama.
class Icon extends StatelessWidget {
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  final TextDirection? textDirection;
  final List<Shadow>? shadows;
  final double? fill;
  final double? weight;
  final double? grade;
  final double? opticalSize;

  const Icon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
    this.textDirection,
    this.shadows,
    this.fill,
    this.weight,
    this.grade,
    this.opticalSize,
  });

  @override
  Widget build(BuildContext context) {
    final glyph = icon == null ? null : _map[_k(icon!)];
    if (glyph == null) {
      return m.Icon(icon,
          size: size,
          color: color,
          semanticLabel: semanticLabel,
          textDirection: textDirection,
          shadows: shadows);
    }
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24.0;
    var c = color ?? theme.color ?? Colors.white;
    final op = theme.opacity;
    if (op != null && op != 1.0) c = c.withValues(alpha: c.a * op);
    Widget w = SizedBox(
      width: s,
      height: s,
      child: CustomPaint(
        painter: _GlyphPainter(glyph, c, 1.0),
        isComplex: false,
        willChange: false,
      ),
    );
    if (shadows != null && shadows!.isNotEmpty) {
      w = DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            for (final sh in shadows!)
              BoxShadow(color: sh.color, blurRadius: sh.blurRadius, offset: sh.offset)
          ],
          shape: BoxShape.circle,
        ),
        child: w,
      );
    }
    return Semantics(label: semanticLabel, child: ExcludeSemantics(child: w));
  }
}
