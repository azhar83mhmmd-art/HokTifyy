import 'dart:ui';
import 'package:flutter/material.dart';
import 'vy_glass.dart';
import 'vy_icons.dart';

/// Pemutar penuh Vynora (sampul penuh, toggle Audio/Video, kontrol kaca, volume, aksi bawah).
/// Widget mandiri: sambungkan data dan callback ke player yang sudah ada.
class VyPlayerScreen extends StatefulWidget {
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
    this.isVideo = false,
    this.qualityLabel,
    this.volume = 0.5,
    this.outputActive = false,
    this.sleepActive = false,
    this.onModeChanged,
    this.onLike,
    this.onMore,
    this.onShuffle,
    this.onRepeat,
    this.onVolume,
    this.onOutput,
    this.onLyrics,
    this.onQueue,
    this.onShare,
    this.onSleep,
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
  final bool isVideo;
  final String? qualityLabel; // contoh: 'Opus · 140 kbps'
  final double volume; // 0..1
  final bool outputActive;
  final bool sleepActive;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onClose;
  final ValueChanged<bool>? onModeChanged; // true = Video
  final VoidCallback? onLike;
  final VoidCallback? onMore;
  final VoidCallback? onShuffle;
  final VoidCallback? onRepeat;
  final ValueChanged<double>? onVolume;
  final VoidCallback? onOutput;
  final VoidCallback? onLyrics;
  final VoidCallback? onQueue;
  final VoidCallback? onShare;
  final VoidCallback? onSleep;

  @override
  State<VyPlayerScreen> createState() => _VyPlayerScreenState();
}

class _VyPlayerScreenState extends State<VyPlayerScreen> {
  double? _drag;
  double? _vol;

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.duration.inMilliseconds <= 0 ? 1 : widget.duration.inMilliseconds;
    final live = (widget.position.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final value = _drag ?? live;
    final shownPos = Duration(milliseconds: (value * totalMs).round());
    final remain = widget.duration - shownPos;
    final h = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: const Color(0xFF14110F),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.art != null)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
              child: Opacity(opacity: 0.7, child: Image(image: widget.art!, fit: BoxFit.cover)),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x33000000), Color(0xB3000000)],
              ),
            ),
          ),
          // Sampul penuh di bagian atas, memudar halus ke latar.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: h * 0.52,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black, Colors.black, Colors.transparent],
                stops: [0, 0.72, 1],
              ).createShader(r),
              child: widget.art == null
                  ? Container(color: const Color(0xFF2A2420))
                  : Image(image: widget.art!, fit: BoxFit.cover),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          Row(children: [
                            GestureDetector(
                              onTap: widget.onClose,
                              child: const _GlassCircle(size: 42, child: VyIcon('chevron_down', size: 22)),
                            ),
                            const SizedBox(width: 12),
                            const Text('Sedang diputar',
                                style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                          ]),
                          const Spacer(),
                          if (widget.onModeChanged != null) Center(child: _modeToggle()),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _Marquee(
                                      widget.title,
                                      const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(widget.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 18)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              if (widget.onLike != null)
                                GestureDetector(
                                  onTap: widget.onLike,
                                  child: _GlassCircle(
                                    size: 54,
                                    child: VyIcon(widget.liked ? 'heart_fill' : 'heart',
                                        size: 26, color: widget.liked ? const Color(0xFFFF5A7A) : Colors.white),
                                  ),
                                ),
                              if (widget.onMore != null) ...[
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: widget.onMore,
                                  child: const _GlassCircle(size: 54, child: VyIcon('more', size: 24)),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 26),
                          _seekBar(value, totalMs),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_fmt(shownPos), style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 14)),
                                if (widget.qualityLabel != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: const Color(0x59FFFFFF)),
                                    ),
                                    child: Text(widget.qualityLabel!,
                                        style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13)),
                                  ),
                                Text('-${_fmt(remain.isNegative ? Duration.zero : remain)}',
                                    style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 14)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _tap(widget.onShuffle,
                                  VyIcon('shuffle', size: 26, color: widget.shuffle ? Colors.white : const Color(0x99FFFFFF))),
                              _tap(widget.onPrev, const VyIcon('prev', size: 48)),
                              _tap(widget.onPlayPause, VyIcon(widget.playing ? 'pause' : 'play', size: 70)),
                              _tap(widget.onNext, const VyIcon('next', size: 48)),
                              _tap(widget.onRepeat,
                                  VyIcon('repeat', size: 26, color: widget.repeat ? Colors.white : const Color(0x99FFFFFF))),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Row(children: [
                            const VyIcon('volume_low', size: 22, color: Color(0xCCFFFFFF)),
                            Expanded(child: _volumeBar()),
                            const VyIcon('volume_high', size: 22, color: Color(0xCCFFFFFF)),
                            const SizedBox(width: 14),
                            _tap(widget.onOutput,
                                VyIcon('bluetooth', size: 26, color: widget.outputActive ? Colors.white : const Color(0xCCFFFFFF))),
                          ]),
                          const SizedBox(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _tap(widget.onLyrics, const VyIcon('lyrics', size: 28, color: Color(0xCCFFFFFF))),
                              _tap(widget.onQueue, const VyIcon('list', size: 28, color: Color(0xCCFFFFFF))),
                              _tap(widget.onShare, const VyIcon('share', size: 28, color: Color(0xCCFFFFFF))),
                              _tap(widget.onSleep,
                                  VyIcon('moon', size: 28, color: widget.sleepActive ? const Color(0xFF8FE8FF) : const Color(0xCCFFFFFF))),
                            ],
                          ),
                          const SizedBox(height: 18),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tap(VoidCallback? onTap, Widget child) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(8), child: child),
      );

  Widget _seekBar(double value, int totalMs) => SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 7,
          activeTrackColor: const Color(0xE6FFFFFF),
          inactiveTrackColor: const Color(0x40FFFFFF),
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 0, elevation: 0, pressedElevation: 0),
          overlayShape: SliderComponentShape.noOverlay,
          trackShape: const RoundedRectSliderTrackShape(),
        ),
        child: Slider(
          value: value,
          onChanged: (v) => setState(() => _drag = v),
          onChangeEnd: (v) {
            widget.onSeek(Duration(milliseconds: (v * totalMs).round()));
            setState(() => _drag = null);
          },
        ),
      );

  Widget _volumeBar() => SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 6,
          activeTrackColor: const Color(0xE6FFFFFF),
          inactiveTrackColor: const Color(0x40FFFFFF),
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 0, elevation: 0, pressedElevation: 0),
          overlayShape: SliderComponentShape.noOverlay,
        ),
        child: Slider(
          value: (_vol ?? widget.volume).clamp(0.0, 1.0),
          onChanged: widget.onVolume == null
              ? null
              : (v) {
                  setState(() => _vol = v);
                  widget.onVolume!(v);
                },
          onChangeEnd: (_) => setState(() => _vol = null),
        ),
      );

  Widget _modeToggle() {
    Widget seg(String t, bool video) {
      final on = widget.isVideo == video;
      return GestureDetector(
        onTap: () => widget.onModeChanged!(video),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 104,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? const Color(0x40FFFFFF) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: on ? Border.all(color: const Color(0x33FFFFFF)) : null,
          ),
          child: Text(t,
              style: TextStyle(
                  color: on ? Colors.white : const Color(0xB3FFFFFF), fontSize: 17, fontWeight: FontWeight.w500)),
        ),
      );
    }

    return VyGlass(
      radius: 26,
      blur: 20,
      tint: const Color(0x1AFFFFFF),
      padding: const EdgeInsets.all(4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [seg('Audio', false), seg('Video', true)]),
    );
  }
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.size, required this.child});
  final double size;
  final Widget child;
  @override
  Widget build(BuildContext context) => VyGlass(
        radius: size / 2,
        blur: 18,
        tint: const Color(0x26FFFFFF),
        child: SizedBox(width: size, height: size, child: Center(child: child)),
      );
}

/// Teks yang berjalan menyamping bila terlalu panjang.
class _Marquee extends StatefulWidget {
  const _Marquee(this.text, this.style);
  final String text;
  final TextStyle style;
  @override
  State<_Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<_Marquee> {
  final ScrollController _c = ScrollController();
  bool _alive = true;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(covariant _Marquee old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text && _c.hasClients) _c.jumpTo(0);
  }

  Future<void> _run() async {
    while (_alive) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!_alive || !_c.hasClients) continue;
      final max = _c.position.maxScrollExtent;
      if (max <= 0) continue;
      await _c.animateTo(max, duration: Duration(milliseconds: (max * 28).round() + 600), curve: Curves.linear);
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!_alive || !_c.hasClients) continue;
      await _c.animateTo(0, duration: const Duration(milliseconds: 500), curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _alive = false;
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        controller: _c,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Text(widget.text, maxLines: 1, softWrap: false, style: widget.style),
      );
}
