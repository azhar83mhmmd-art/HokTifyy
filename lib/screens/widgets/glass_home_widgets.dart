import 'package:flutter/foundation.dart' show ValueListenable;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:streambeats/core/icons/vynora_icon.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsx_plus/iconsx_plus.dart';

import 'package:streambeats/blocs/media_player/streambeats_player_cubit.dart';
import 'package:streambeats/blocs/mini_player/mini_player_cubit.dart';
import 'package:streambeats/core/models/exported.dart';
import 'package:streambeats/core/models/media_playlist_model.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/screens/screen/common_views/artist_view.dart';
import 'package:streambeats/screens/widgets/more_bottom_sheet.dart';
import 'package:streambeats/screens/widgets/radial_quick_menu.dart';
import 'package:streambeats/utils/load_image.dart';

// =============================================================================
// Beranda bergaya kaca (glassmorphism), dialihkan dari tata letak Beranda
// Metrolist: sapaan, pilihan cepat, streak, chip suasana, "Lanjutkan",
// "Pilihan untuk kamu" (daftar berhalaman), "Andalan kamu" (grid berhalaman)
// dan "Mirip dengan ...". Semua data berasal dari sumber HokTifyy sendiri
// (riwayat putar + section plugin) - tidak ada data tiruan.
// =============================================================================

/// Sapaan sesuai jam (sama dengan sapaan lama HokTifyy).
String homeGreeting([DateTime? now]) {
  final hour = (now ?? DateTime.now()).hour;
  if (hour < 12) return 'Selamat pagi';
  if (hour < 15) return 'Selamat siang';
  if (hour < 18) return 'Selamat sore';
  return 'Selamat malam';
}

void _playTracks(
    BuildContext context, List<Track> tracks, int index, String title) {
  if (tracks.isEmpty) return;
  HapticFeedback.selectionClick();
  context.read<StreamBeatsPlayerCubit>().streambeatsPlayer.loadPlaylist(
        Playlist(tracks: tracks, title: title),
        idx: index.clamp(0, tracks.length - 1).toInt(),
        doPlay: true,
      );
}

String _artistsOf(Track t) => t.artists.map((a) => a.name).join(', ');

// -----------------------------------------------------------------------------
// Permukaan kaca + efek tekan
// -----------------------------------------------------------------------------

/// Permukaan kaca. [blur] > 0 memakai BackdropFilter sungguhan (dipakai
/// hemat: tombol melayang, header). Untuk kartu/tile cukup isian tembus
/// pandang + bingkai tipis agar scroll tetap ringan.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 20,
    this.circle = false,
    this.blur = 0,
    this.tint,
    this.fillAlpha = 0.08,
    this.borderAlpha = 0.10,
    this.borderColor,
    this.padding,
  });

  final Widget child;
  final double radius;
  final bool circle;
  final double blur;
  final Color? tint;
  final double fillAlpha;
  final double borderAlpha;
  final Color? borderColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final base = tint ?? Colors.white;
    final decoration = BoxDecoration(
      shape: circle ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: circle ? null : BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          base.withValues(alpha: (fillAlpha + 0.05).clamp(0.0, 1.0).toDouble()),
          base.withValues(alpha: fillAlpha),
        ],
      ),
      border: Border.all(
        color: (borderColor ?? Colors.white).withValues(alpha: borderAlpha),
        width: 1,
      ),
    );

    Widget body = DecoratedBox(
      decoration: decoration,
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );

    if (blur > 0) {
      body = BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: body,
      );
    }
    return circle
        ? ClipOval(child: body)
        : ClipRRect(borderRadius: BorderRadius.circular(radius), child: body);
  }
}

/// Mengecil halus saat disentuh.
class GlassTap extends StatefulWidget {
  const GlassTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.96,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<GlassTap> createState() => _GlassTapState();
}

class _GlassTapState extends State<GlassTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Tombol bulat kaca (tombol aksi di header, tombol acak, dsb.).
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 46,
    this.iconSize = 22,
    this.tooltip,
    this.blur = 18,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final String? tooltip;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final button = GlassTap(
      onTap: onTap,
      scale: 0.9,
      child: SizedBox(
        width: size,
        height: size,
        child: GlassSurface(
          circle: true,
          blur: blur,
          tint: const Color(0x2EFFFFFF),
          fillAlpha: 0.55,
          borderAlpha: 0.16,
          child: Center(
            child: Icon(icon, size: iconSize, color: Colors.white),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

// -----------------------------------------------------------------------------
// Judul bagian
// -----------------------------------------------------------------------------

class GlassSectionTitle extends StatelessWidget {
  const GlassSectionTitle({
    super.key,
    required this.title,
    this.onTap,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 26, 16, 12),
  });

  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 24,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 2),
                    Icon(Icons.chevron_right_rounded,
                        size: 26, color: Colors.white.withValues(alpha: 0.55)),
                  ],
                ],
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Sapaan besar
// -----------------------------------------------------------------------------

/// Sapaan besar seperti di Vynora. [actions] (timer, notifikasi, menu, avatar)
/// tetap ada di baris kecil di atasnya supaya tidak ada fitur yang hilang.
class GlassGreetingHeader extends StatelessWidget {
  const GlassGreetingHeader({super.key, required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: actions,
          ),
          const SizedBox(height: 18),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              homeGreeting(),
              maxLines: 1,
              style: const TextStyle(
                fontSize: 38,
                height: 1.05,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.4,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Pilihan cepat (grid 2 kolom)
// -----------------------------------------------------------------------------

class GlassQuickPicks extends StatelessWidget {
  const GlassQuickPicks({
    super.key,
    required this.tracks,
    this.title = 'Pilihan Cepat',
    this.maxItems = 6,
  });

  final List<Track> tracks;
  final String title;
  final int maxItems;

  @override
  Widget build(BuildContext context) {
    if (tracks.isEmpty) return const SizedBox.shrink();
    final picks = tracks.take(maxItems).toList();
    final currentId =
        context.select((MiniPlayerCubit c) => c.state.track?.id);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: picks.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisExtent: 54,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemBuilder: (context, i) {
          final t = picks[i];
          return _QuickTile(
            track: t,
            isCurrent: t.id == currentId,
            onTap: () => _playTracks(context, picks, i, title),
          );
        },
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.track,
    required this.isCurrent,
    required this.onTap,
  });

  final Track track;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RadialMenuArtwork(
      track: track,
      child: GlassTap(
        onTap: onTap,
        child: GlassSurface(
          radius: 18,
          tint: const Color(0x1AFFFFFF),
          fillAlpha: 0.74,
          borderAlpha: isCurrent ? 0.45 : 0.07,
          borderColor: isCurrent ? Default_Theme.accentColor2 : Colors.white,
          child: Row(
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: LoadImageCached(
                  imageUrl: track.thumbnail.urlLow ?? track.thumbnail.url,
                  fallbackUrl: track.thumbnail.url,
                  fit: BoxFit.cover,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    track.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.18,
                      fontWeight: FontWeight.w600,
                      color: isCurrent
                          ? Default_Theme.accentColor2
                          : Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Kartu streak (hari berturut-turut)
// -----------------------------------------------------------------------------

class GlassStreakCard extends StatelessWidget {
  const GlassStreakCard({super.key, required this.days});

  final int days;

  static String tierName(int d) {
    if (d >= 30) return 'Api Abadi';
    if (d >= 14) return 'Membara';
    if (d >= 7) return 'Berkobar';
    if (d >= 3) return 'Menyala';
    return 'Percikan';
  }

  @override
  Widget build(BuildContext context) {
    if (days <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: GlassSurface(
        radius: 26,
        tint: const Color(0x1AFFFFFF),
        fillAlpha: 0.70,
        borderAlpha: 0.08,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
        child: Row(
          children: [
            _Flame(size: 62, strong: days >= 7),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$days',
                          style: const TextStyle(
                            fontSize: 34,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        const TextSpan(
                          text: '  hari berturut-turut',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tierName(days),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.62),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Api kecil yang bergoyang pelan (digambar dengan CustomPainter).
class _Flame extends StatefulWidget {
  const _Flame({required this.size, this.strong = false});

  final double size;
  final bool strong;

  @override
  State<_Flame> createState() => _FlameState();
}

class _FlameState extends State<_Flame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _FlamePainter(_c.value, widget.strong),
          ),
        ),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  _FlamePainter(this.t, this.strong);

  final double t;
  final bool strong;

  Path _drop(double w, double h, double tipShift) {
    final tipX = w * 0.5 + tipShift;
    return Path()
      ..moveTo(tipX, 0)
      ..cubicTo(w * 0.60, h * 0.20, w * 0.92, h * 0.40, w * 0.92, h * 0.68)
      ..cubicTo(w * 0.92, h * 0.88, w * 0.74, h, w * 0.5, h)
      ..cubicTo(w * 0.26, h, w * 0.08, h * 0.88, w * 0.08, h * 0.68)
      ..cubicTo(w * 0.08, h * 0.46, w * 0.34, h * 0.34, tipX, 0)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * 0.74;
    final h = size.height * 0.92;
    final phase = t * 2 * math.pi;
    final sway = math.sin(phase) * w * 0.05;
    final breathe = 1 + math.sin(phase * 2) * 0.03;

    canvas.save();
    canvas.translate((size.width - w) / 2, size.height - h);
    canvas.translate(w / 2, h);
    canvas.scale(1, breathe);
    canvas.translate(-w / 2, -h);

    // Cahaya di sekitar api.
    canvas.drawCircle(
      Offset(w / 2, h * 0.66),
      w * 0.62,
      Paint()
        ..color = const Color(0xFFFF9A1F).withValues(alpha: strong ? 0.30 : 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    final outer = _drop(w, h, sway);
    canvas.drawPath(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFFFF8A00), Color(0xFFFFC533), Color(0xFFFFE08A)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Inti api lebih terang.
    canvas.save();
    canvas.translate(w * 0.5, h);
    canvas.scale(0.52, 0.56);
    canvas.translate(-w * 0.5, -h);
    canvas.drawPath(
      _drop(w, h, -sway * 0.6),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFFFFB02E), Color(0xFFFFF3C4)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FlamePainter old) =>
      old.t != t || old.strong != strong;
}

// -----------------------------------------------------------------------------
// Chip suasana
// -----------------------------------------------------------------------------

class GlassMoodChips extends StatelessWidget {
  const GlassMoodChips({super.key});

  static const _moods = <({String label, String query})>[
    (label: 'Senang', query: 'happy feel good songs'),
    (label: 'Bersantai', query: 'chill santai lagu'),
    (label: 'Mengisi energi', query: 'energetic workout hits'),
    (label: 'Perjalanan', query: 'road trip songs'),
    (label: 'Fokus', query: 'focus study music'),
    (label: 'Pesta', query: 'party hits dj'),
    (label: 'Galau', query: 'lagu galau indonesia'),
    (label: 'Romantis', query: 'lagu romantis indonesia'),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _moods.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final mood = _moods[i];
          return Center(
            child: GlassTap(
              scale: 0.94,
              onTap: () {
                HapticFeedback.selectionClick();
                context.go('/Search?query=${Uri.encodeQueryComponent(mood.query)}');
              },
              child: GlassSurface(
                radius: 999,
                tint: const Color(0x1AFFFFFF),
                fillAlpha: 0.72,
                borderAlpha: 0.08,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                child: Text(
                  mood.label,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Carousel kartu ("Lanjutkan", "Mirip dengan ...")
// -----------------------------------------------------------------------------

/// Satu kartu carousel: sampul persegi bersudut membulat + judul/subjudul.
class GlassCardItem {
  const GlassCardItem({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    this.fallbackUrl,
    required this.onTap,
    this.track,
    this.circle = false,
  });

  final String title;
  final String subtitle;
  final String imageUrl;
  final String? fallbackUrl;
  final VoidCallback onTap;

  /// Bila diisi, tekan-lama membuka menu radial lagu.
  final Track? track;
  final bool circle;
}

class GlassCardCarousel extends StatelessWidget {
  const GlassCardCarousel({
    super.key,
    required this.items,
    this.cardWidth = 232,
    this.currentTrackId,
  });

  final List<GlassCardItem> items;
  final double cardWidth;
  final String? currentTrackId;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: cardWidth + 62,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final item = items[i];
          final isCurrent = item.track != null && item.track!.id == currentTrackId;
          Widget card = GlassTap(
            onTap: item.onTap,
            child: SizedBox(
              width: cardWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _GlassArt(
                    size: cardWidth,
                    radius: cardWidth * 0.11,
                    circle: item.circle,
                    imageUrl: item.imageUrl,
                    fallbackUrl: item.fallbackUrl,
                    isCurrent: isCurrent,
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isCurrent
                            ? Default_Theme.accentColor2
                            : Colors.white,
                      ),
                    ),
                  ),
                  if (item.subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                      child: Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Colors.white.withValues(alpha: 0.60),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
          if (item.track != null) {
            card = RadialMenuArtwork(track: item.track!, child: card);
          }
          return card;
        },
      ),
    );
  }
}

class _GlassArt extends StatelessWidget {
  const _GlassArt({
    required this.size,
    required this.radius,
    required this.imageUrl,
    this.fallbackUrl,
    this.circle = false,
    this.isCurrent = false,
  });

  final double size;
  final double radius;
  final String imageUrl;
  final String? fallbackUrl;
  final bool circle;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final shape = circle ? BoxShape.circle : BoxShape.rectangle;
    final br = circle ? null : BorderRadius.circular(radius);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: br,
        border: Border.all(
          color: isCurrent
              ? Default_Theme.accentColor2.withValues(alpha: 0.7)
              : Colors.white.withValues(alpha: 0.08),
          width: isCurrent ? 2 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: circle
            ? BorderRadius.circular(size / 2)
            : BorderRadius.circular(radius),
        child: LoadImageCached(
          imageUrl: imageUrl,
          fallbackUrl: fallbackUrl,
          fit: BoxFit.cover,
          width: size,
          height: size,
        ),
      ),
    );
  }
}

GlassCardItem glassItemFromTrack(
  BuildContext context,
  Track t,
  List<Track> queue,
  String queueTitle,
) {
  return GlassCardItem(
    title: t.title,
    subtitle: _artistsOf(t),
    imageUrl: t.thumbnail.url,
    fallbackUrl: t.thumbnail.urlLow ?? t.thumbnail.url,
    track: t,
    onTap: () => _playTracks(
      context,
      queue,
      queue.indexWhere((e) => e.id == t.id),
      queueTitle,
    ),
  );
}

// -----------------------------------------------------------------------------
// "Pilihan untuk kamu" - daftar berhalaman (3 baris per halaman)
// -----------------------------------------------------------------------------

class GlassPickList extends StatefulWidget {
  const GlassPickList({
    super.key,
    required this.title,
    required this.tracks,
    this.rowsPerPage = 3,
    this.maxItems = 15,
  });

  final String title;
  final List<Track> tracks;
  final int rowsPerPage;
  final int maxItems;

  @override
  State<GlassPickList> createState() => _GlassPickListState();
}

class _GlassPickListState extends State<GlassPickList> {
  late final PageController _page = PageController(viewportFraction: 0.92);

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tracks.isEmpty) return const SizedBox.shrink();
    final tracks = widget.tracks.take(widget.maxItems).toList();
    final pages = (tracks.length / widget.rowsPerPage).ceil();
    final currentId =
        context.select((MiniPlayerCubit c) => c.state.track?.id);
    const rowH = 64.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassSectionTitle(
          title: widget.title,
          trailing: GlassTap(
            scale: 0.9,
            onTap: () => _playTracks(context, tracks, 0, widget.title),
            child: SizedBox(
              width: 34,
              height: 34,
              child: GlassSurface(
                circle: true,
                tint: const Color(0x1AFFFFFF),
                fillAlpha: 0.85,
                borderAlpha: 0.08,
                child: const Center(
                  child: Icon(Icons.play_arrow_rounded,
                      size: 22, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          height: rowH * widget.rowsPerPage,
          child: PageView.builder(
            controller: _page,
            padEnds: false,
            physics: const BouncingScrollPhysics(),
            itemCount: pages,
            itemBuilder: (context, p) {
              final start = p * widget.rowsPerPage;
              final end = math.min(start + widget.rowsPerPage, tracks.length);
              return Padding(
                padding: EdgeInsets.only(left: p == 0 ? 16 : 6, right: 10),
                child: Column(
                  children: [
                    for (var i = start; i < end; i++)
                      SizedBox(
                        height: rowH,
                        child: _PickRow(
                          track: tracks[i],
                          isCurrent: tracks[i].id == currentId,
                          showDivider: i < end - 1,
                          onTap: () =>
                              _playTracks(context, tracks, i, widget.title),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.track,
    required this.isCurrent,
    required this.showDivider,
    required this.onTap,
  });

  final Track track;
  final bool isCurrent;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RadialMenuArtwork(
      track: track,
      child: GlassTap(
        scale: 0.985,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: showDivider
                ? Border(
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: 0.10),
                      width: 0.8,
                    ),
                  )
                : null,
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: LoadImageCached(
                    imageUrl: track.thumbnail.urlLow ?? track.thumbnail.url,
                    fallbackUrl: track.thumbnail.url,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: isCurrent
                            ? Default_Theme.accentColor2
                            : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _artistsOf(track),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Colors.white.withValues(alpha: 0.60),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showMoreBottomSheet(context, track),
                child: SizedBox(
                  width: 40,
                  height: 46,
                  child: Icon(Icons.more_vert_rounded,
                      size: 22, color: Colors.white.withValues(alpha: 0.85)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// "Andalan kamu" - grid 3 kolom berhalaman, bentuk campuran
// -----------------------------------------------------------------------------

class GlassFavoritesGrid extends StatefulWidget {
  const GlassFavoritesGrid({
    super.key,
    required this.title,
    required this.items,
    this.columns = 3,
    this.rowsPerPage = 3,
  });

  final String title;
  final List<GlassCardItem> items;
  final int columns;
  final int rowsPerPage;

  @override
  State<GlassFavoritesGrid> createState() => _GlassFavoritesGridState();
}

class _GlassFavoritesGridState extends State<GlassFavoritesGrid> {
  final PageController _page = PageController();
  int _index = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final perPage = widget.columns * widget.rowsPerPage;
    final pages = (widget.items.length / perPage).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassSectionTitle(title: widget.title),
        LayoutBuilder(
          builder: (context, c) {
            const hPad = 16.0;
            const gap = 12.0;
            final tile =
                (c.maxWidth - hPad * 2 - gap * (widget.columns - 1)) /
                    widget.columns;
            final rowH = tile + 40;
            // Halaman terakhir yang tidak penuh tetap memakai tinggi yang sama
            // agar tidak melompat saat digeser.
            final rows = math.min(
              widget.rowsPerPage,
              (widget.items.length / widget.columns).ceil(),
            );
            return Column(
              children: [
                SizedBox(
                  height: rowH * rows,
                  child: PageView.builder(
                    controller: _page,
                    physics: const BouncingScrollPhysics(),
                    itemCount: pages,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, p) {
                      final start = p * perPage;
                      final end =
                          math.min(start + perPage, widget.items.length);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: hPad),
                        child: Wrap(
                          spacing: gap,
                          runSpacing: 0,
                          children: [
                            for (var i = start; i < end; i++)
                              SizedBox(
                                width: tile,
                                height: rowH,
                                child: _FavTile(
                                    item: widget.items[i], size: tile),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (pages > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < pages; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _index ? 8 : 6,
                            height: i == _index ? 8 : 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(
                                  alpha: i == _index ? 0.95 : 0.35),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FavTile extends StatelessWidget {
  const _FavTile({required this.item, required this.size});

  final GlassCardItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget tile = GlassTap(
      onTap: item.onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GlassArt(
            size: size,
            radius: size * 0.17,
            circle: item.circle,
            imageUrl: item.imageUrl,
            fallbackUrl: item.fallbackUrl,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              if (item.circle)
                Icon(Icons.chevron_right_rounded,
                    size: 20, color: Colors.white.withValues(alpha: 0.7)),
            ],
          ),
        ],
      ),
    );
    if (item.track != null) {
      tile = RadialMenuArtwork(track: item.track!, child: tile);
    }
    return tile;
  }
}

/// Susun item "Andalan kamu": lagu (kotak membulat) dan artis (lingkaran)
/// bergantian, urut dari yang paling sering diputar.
List<GlassCardItem> buildFavoriteItems(
  BuildContext context, {
  required List<Track> tracks,
  required List<ArtistSummary> artists,
  required String pluginId,
  int maxItems = 18,
}) {
  final out = <GlassCardItem>[];
  final tracksCapped = tracks.take(9).toList();
  var ti = 0;
  var ai = 0;
  while (out.length < maxItems && (ti < tracksCapped.length || ai < artists.length)) {
    if (ti < tracksCapped.length) {
      final t = tracksCapped[ti++];
      out.add(GlassCardItem(
        title: t.title,
        subtitle: _artistsOf(t),
        imageUrl: t.thumbnail.url,
        fallbackUrl: t.thumbnail.urlLow ?? t.thumbnail.url,
        track: t,
        onTap: () => _playTracks(context, tracksCapped, tracksCapped.indexOf(t), 'Andalan kamu'),
      ));
    }
    if (out.length < maxItems && ai < artists.length) {
      final a = artists[ai++];
      final img = a.thumbnail?.url;
      if (img == null || img.isEmpty) continue;
      out.add(GlassCardItem(
        title: a.name,
        subtitle: a.subtitle ?? '',
        imageUrl: img,
        fallbackUrl: a.thumbnail?.urlLow,
        circle: true,
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ArtistView(artist: a, pluginId: pluginId),
            ),
          );
        },
      ));
    }
  }
  return out;
}

// -----------------------------------------------------------------------------
// "Mirip dengan ..." - header dengan sampul kecil
// -----------------------------------------------------------------------------

class GlassSimilarHeader extends StatelessWidget {
  const GlassSimilarHeader({
    super.key,
    required this.label,
    required this.title,
    required this.imageUrl,
  });

  final String label;
  final String title;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: SizedBox(
              width: 44,
              height: 44,
              child: LoadImageCached(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.white.withValues(alpha: 0.62),
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 26,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    color: Colors.white,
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

// -----------------------------------------------------------------------------
// Latar Beranda: rona gelap dari warna sampul + judul kecil saat di-scroll
// -----------------------------------------------------------------------------

/// Gradasi latar. [tone] biasanya warna dominan sampul lagu terakhir.
class GlassHomeBackdrop extends StatelessWidget {
  const GlassHomeBackdrop({super.key, required this.tone});

  final Color tone;

  @override
  Widget build(BuildContext context) {
    final top = Color.lerp(Default_Theme.themeColor, tone, 0.34)!;
    return IgnorePointer(
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: top),
        duration: const Duration(milliseconds: 700),
        builder: (context, color, _) => DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color ?? top,
                Default_Theme.themeColor.withValues(alpha: 1),
              ],
              stops: const [0.0, 0.42],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Judul "Beranda" kecil + scrim kabur di bawah status bar, muncul saat
/// halaman digulir (seperti Vynora).
class GlassPinnedTitle extends StatelessWidget {
  const GlassPinnedTitle({super.key, required this.scrollOffset});

  final ValueListenable<double> scrollOffset;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return ValueListenableBuilder<double>(
      valueListenable: scrollOffset,
      builder: (context, offset, _) {
        final v = ((offset - 70) / 60).clamp(0.0, 1.0).toDouble();
        if (v <= 0) return const SizedBox.shrink();
        return IgnorePointer(
          child: Opacity(
            opacity: v,
            child: SizedBox(
              height: topInset + 56,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Default_Theme.themeColor.withValues(alpha: 0.82),
                          Default_Theme.themeColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, topInset + 10, 20, 0),
                      child: const Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          'Beranda',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Tombol acak melayang (seperti FAB acak Metrolist).
class GlassShuffleFab extends StatelessWidget {
  const GlassShuffleFab({super.key, required this.tracks});

  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    if (tracks.isEmpty) return const SizedBox.shrink();
    return GlassCircleButton(
      icon: MingCute.shuffle_2_fill,
      tooltip: 'Putar acak',
      size: 48,
      iconSize: 23,
      onTap: () {
        final shuffled = [...tracks]..shuffle();
        _playTracks(context, shuffled, 0, 'Acak');
      },
    );
  }
}
