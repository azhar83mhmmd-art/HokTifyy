import 'dart:ui';
import 'package:flutter/material.dart';
import 'vy_icons.dart';
import 'vy_glass.dart';

/// Layar pemutar penuh Vynora. Widget mandiri: tidak membuat audio player,
/// cukup sambungkan data dan callback ke audio_service / handler yang sudah ada.
///
/// Contoh:
///   VyPlayerScreen(
///     title: item.title, artist: item.artist, art: NetworkImage(item.artUri.toString()),
///     position: pos, duration: dur, playing: playing, liked: liked,
///     onPlayPause: handler.playing ? handler.pause : handler.play,
///     onNext: handler.skipToNext, onPrev: handler.skipToPrevious,
///     onSeek: handler.seek, onLike: toggleLike, onClose: () => Navigator.pop(context),
///   )
class VyPlayerScreen extends StatelessWidget {
  const VyPlayerScreen({
    super.key,
    required this.title,
    required this.artist,
    required this.position,
    required this.duration,
    required this.playing,
    required this.onPlayPause,
    required this.onNext,
    required this.onPrev,
    required this.onSeek,
    required this.onClose,
    this.art,
    this.liked = false,
    this.shuffle = false,
    this.repeat = false,
    this.onLike,
    this.onShuffle,
    this.onRepeat,
    this.onQueue,
    this.onLyrics,
  });

  final String title;
  final String artist;
  final ImageProvider? art;
  final Duration position;
  final Duration duration;
  final bool playing;
  final bool liked;
  final bool shuffle;
  final bool repeat;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onClose;
  final VoidCallback? onLike;
  final VoidCallback? onShuffle;
  final VoidCallback? onRepeat;
  final VoidCallback? onQueue;
  final VoidCallback? onLyrics;

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final total = duration.inMilliseconds <= 0 ? 1 : duration.inMilliseconds;
    final value = (position.inMilliseconds / total).clamp(0.0, 1.0);
    final size = MediaQuery.of(context).size;
    final artSize = (size.width - 64).clamp(220.0, 420.0);

    return Scaffold(
      backgroundColor: const Color(0xFF0B1210),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (art != null)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: Opacity(opacity: 0.55, child: Image(image: art!, fit: BoxFit.cover)),
            ),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66000000), Color(0xCC0B1210)],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _GlassBtn(icon: 'chevron_down', onTap: onClose, tooltip: 'Tutup'),
                      const Spacer(),
                      if (onLyrics != null) _GlassBtn(icon: 'note', onTap: onLyrics!, tooltip: 'Lirik'),
                      if (onQueue != null) ...[
                        const SizedBox(width: 10),
                        _GlassBtn(icon: 'queue', onTap: onQueue!, tooltip: 'Antrean'),
                      ],
                    ],
                  ),
                  const Spacer(),
                  AnimatedScale(
                    scale: playing ? 1.0 : 0.92,
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutBack,
                    child: Container(
                      width: artSize,
                      height: artSize,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        color: const Color(0xFF1A2420),
                        image: art == null ? null : DecorationImage(image: art!, fit: BoxFit.cover),
                        boxShadow: const [
                          BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 22)),
                        ],
                      ),
                      child: art == null ? const Center(child: VyIcon('note', size: 72, color: Color(0x66FFFFFF))) : null,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 16)),
                          ],
                        ),
                      ),
                      if (onLike != null)
                        IconButton(
                          onPressed: onLike,
                          tooltip: 'Suka',
                          icon: VyIcon(liked ? 'heart_fill' : 'heart', size: 26,
                              color: liked ? const Color(0xFFFF5A7A) : Colors.white),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: const Color(0x33FFFFFF),
                      thumbColor: Colors.white,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                    ),
                    child: Slider(
                      value: value,
                      onChanged: (v) => onSeek(Duration(milliseconds: (v * total).round())),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_fmt(position), style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12)),
                        Text(_fmt(duration), style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  VyGlass(
                    radius: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _Tap(onShuffle, VyIcon('shuffle', size: 24, color: shuffle ? Colors.white : const Color(0x80FFFFFF))),
                        _Tap(onPrev, const VyIcon('prev', size: 34)),
                        GestureDetector(
                          onTap: onPlayPause,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 68,
                            height: 68,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                            child: Center(
                              child: VyIcon(playing ? 'pause' : 'play', size: 34, color: const Color(0xFF0B1210)),
                            ),
                          ),
                        ),
                        _Tap(onNext, const VyIcon('next', size: 34)),
                        _Tap(onRepeat, VyIcon('repeat', size: 24, color: repeat ? Colors.white : const Color(0x80FFFFFF))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tap extends StatelessWidget {
  const _Tap(this.onTap, this.child);
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(8), child: child),
      );
}

class _GlassBtn extends StatelessWidget {
  const _GlassBtn({required this.icon, required this.onTap, required this.tooltip});
  final String icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: onTap,
          child: VyGlass(
            radius: 22,
            blur: 20,
            child: SizedBox(width: 44, height: 44, child: Center(child: VyIcon(icon, size: 22))),
          ),
        ),
      );
}
