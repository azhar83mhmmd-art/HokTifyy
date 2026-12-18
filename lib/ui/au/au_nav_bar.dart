// Dok bawah bergaya Auvalys untuk Vynora:
//  - mini player kaca berbentuk kapsul (piringan berputar, suka, lanjut, putar),
//  - bar tab kaca 4 tombol (Beranda, Cari, Pustaka, Kamu) dengan "puck" yang
//    meluncur, bisa digeser, dan melipat jadi satu lingkaran saat scroll turun.
// Logika pemutar, router, dan transisi sampul tetap memakai milik Vynora.
import 'dart:math' as math;
import 'dart:ui' as ui show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:streambeats/blocs/media_player/streambeats_player_cubit.dart';
import 'package:streambeats/blocs/mini_player/mini_player_cubit.dart';
import 'package:streambeats/blocs/player_overlay/player_overlay_cubit.dart';
import 'package:streambeats/l10n/app_localizations.dart';
import 'package:streambeats/screens/screen/player_screen.dart'
    show PlayerLikeButton;
import 'package:streambeats/screens/widgets/artwork_anchors.dart';
import 'package:streambeats/ui/au/au_tokens.dart';
import 'package:streambeats/ui/vy_icons.dart';

/// Dok: mini player (bila ada lagu) di atas bar tab, margin samping 22.
class AuDock extends StatelessWidget {
  const AuDock({
    super.key,
    required this.navigationShell,
    required this.collapsed,
  });

  final StatefulNavigationShell navigationShell;

  /// Diisi pendengar scroll di GlobalFooter (true = bar terlipat).
  final ValueNotifier<bool> collapsed;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 6, 22, bottom + 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BlocBuilder<MiniPlayerCubit, MiniPlayerState>(
            builder: (context, state) {
              return AnimatedSize(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child: state.isVisible
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AuMiniPlayer(state: state),
                      )
                    : const SizedBox(width: double.infinity),
              );
            },
          ),
          AuTabBar(navigationShell: navigationShell, collapsed: collapsed),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bar tab
// ---------------------------------------------------------------------------
class AuTabBar extends StatefulWidget {
  const AuTabBar({
    super.key,
    required this.navigationShell,
    required this.collapsed,
  });

  final StatefulNavigationShell navigationShell;
  final ValueNotifier<bool> collapsed;

  @override
  State<AuTabBar> createState() => _AuTabBarState();
}

class _AuTabBarState extends State<AuTabBar> with TickerProviderStateMixin {
  static const double _h = 72;
  static const double _pad = 4;

  // Urutan tab di bar -> indeks cabang router Vynora
  // (0 Beranda, 2 Cari, 1 Pustaka, 3 Kamu/Pengaturan).
  static const List<int> _branches = [0, 2, 1, 3];
  static const List<String> _icons = ['home', 'search', 'library', 'person'];
  static const List<String> _iconsOn = [
    'home_fill',
    'search',
    'library',
    'person'
  ];

  // pegas puck: rasio redam 0,86, kekakuan 380 (seperti Auvalys)
  static const SpringDescription _spring =
      SpringDescription(mass: 1, stiffness: 380, damping: 33.5);

  late final AnimationController _pos; // posisi puck (indeks tab pecahan)
  late final AnimationController _press; // 0..1 puck membesar saat disentuh
  late final AnimationController _fold; // 0 terbuka .. 1 terlipat

  bool _dragging = false;
  double _dragStartPos = 0;
  double _accum = 0;
  double _tabW = 80;

  int _tabOfBranch(int branch) {
    final i = _branches.indexOf(branch);
    return i < 0 ? 0 : i;
  }

  @override
  void initState() {
    super.initState();
    _pos = AnimationController.unbounded(
      vsync: this,
      value: _tabOfBranch(widget.navigationShell.currentIndex).toDouble(),
    );
    _press = AnimationController(vsync: this, value: 0);
    _fold = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: widget.collapsed.value ? 1 : 0,
    );
    widget.collapsed.addListener(_onCollapsed);
  }

  @override
  void didUpdateWidget(covariant AuTabBar old) {
    super.didUpdateWidget(old);
    if (old.collapsed != widget.collapsed) {
      old.collapsed.removeListener(_onCollapsed);
      widget.collapsed.addListener(_onCollapsed);
    }
    final tab = _tabOfBranch(widget.navigationShell.currentIndex);
    if (!_dragging && (_pos.value - tab).abs() > 0.001 && !_pos.isAnimating) {
      _glide(tab.toDouble());
    }
  }

  @override
  void dispose() {
    widget.collapsed.removeListener(_onCollapsed);
    _pos.dispose();
    _press.dispose();
    _fold.dispose();
    super.dispose();
  }

  void _onCollapsed() {
    _fold.animateTo(widget.collapsed.value ? 1 : 0,
        curve: Curves.easeInOutCubic);
  }

  void _glide(double target) {
    _press.animateTo(1, duration: const Duration(milliseconds: 90));
    _pos.animateWith(SpringSimulation(_spring, _pos.value, target, _pos.velocity));
    Future<void>.delayed(const Duration(milliseconds: 240), () {
      if (mounted && !_dragging) {
        _press.animateTo(0,
            duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  void _select(int tab) {
    final shell = widget.navigationShell;
    final branch = _branches[tab];
    HapticFeedback.selectionClick();
    shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
  }

  int _tabAt(double dx) =>
      ((dx - _pad) / _tabW).floor().clamp(0, _branches.length - 1).toInt();

  void _onTapUp(TapUpDetails d) {
    final tab = _tabAt(d.localPosition.dx);
    final current = _tabOfBranch(widget.navigationShell.currentIndex);
    if (tab != current) _glide(tab.toDouble());
    _select(tab);
  }

  void _dragStart(DragStartDetails d) {
    final left = _pad + _pos.value * _tabW;
    if (d.localPosition.dx < left || d.localPosition.dx > left + _tabW) {
      _dragging = false;
      return;
    }
    _dragging = true;
    _pos.stop();
    _dragStartPos = _pos.value;
    _accum = 0;
    _press.animateTo(1, duration: const Duration(milliseconds: 120));
    HapticFeedback.selectionClick();
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (!_dragging) return;
    _accum += d.delta.dx;
    _pos.value = (_dragStartPos + _accum / _tabW).clamp(0.0, 3.0).toDouble();
  }

  void _dragEnd(DragEndDetails d) {
    if (!_dragging) return;
    _dragging = false;
    final target = _pos.value.round().clamp(0, _branches.length - 1).toInt();
    final current = _tabOfBranch(widget.navigationShell.currentIndex);
    _glide(target.toDouble());
    if (target != current) _select(target);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final labels = <String>[
      l10n.navHome,
      l10n.navSearch,
      isId ? 'Pustaka' : l10n.navLibrary,
      isId ? 'Kamu' : 'You',
    ];
    final current = _tabOfBranch(widget.navigationShell.currentIndex);

    return LayoutBuilder(builder: (context, cons) {
      final full = cons.maxWidth;
      _tabW = (full - 2 * _pad) / _branches.length;
      return AnimatedBuilder(
        animation: Listenable.merge([_fold, _pos, _press]),
        builder: (context, _) {
          final f = Curves.easeInOutCubic
              .transform(_fold.value.clamp(0.0, 1.0).toDouble());
          final w = ui.lerpDouble(full, _h, f)!;
          final press = _press.value.clamp(0.0, 1.0).toDouble();
          final puckH = _h * 0.875;
          final puckLeft = _pad + _pos.value * _tabW;
          final tabsOpacity = (1 - f * 1.8).clamp(0.0, 1.0).toDouble();
          final pillOpacity = ((f - 0.4) / 0.6).clamp(0.0, 1.0).toDouble();

          return Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: w,
              height: _h,
              child: AuGlass(
                child: Stack(
                  children: [
                    // ---- bar terbuka ----
                    Positioned.fill(
                      child: Opacity(
                        opacity: tabsOpacity,
                        child: IgnorePointer(
                          ignoring: f > 0.3,
                          child: OverflowBox(
                            alignment: Alignment.centerLeft,
                            minWidth: full,
                            maxWidth: full,
                            minHeight: _h,
                            maxHeight: _h,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: _onTapUp,
                              onHorizontalDragStart: _dragStart,
                              onHorizontalDragUpdate: _dragUpdate,
                              onHorizontalDragEnd: _dragEnd,
                              child: SizedBox(
                                width: full,
                                height: _h,
                                child: Stack(
                                  children: [
                                    // puck: tint datar 10 %, membesar saat disentuh
                                    Positioned(
                                      left: puckLeft,
                                      top: (_h - puckH) / 2,
                                      width: _tabW,
                                      height: puckH,
                                      child: Transform.scale(
                                        scale: 1 + 0.12 * press,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            color: Colors.white.withValues(
                                                alpha: 0.10 + 0.08 * press),
                                            border: Border.all(
                                              color: Colors.white.withValues(
                                                  alpha: 0.20 * press),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(_pad),
                                      child: Row(
                                        children: [
                                          for (var i = 0;
                                              i < _branches.length;
                                              i++)
                                            Expanded(
                                              child: _tabItem(
                                                  i, labels[i], current),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // ---- bar terlipat: satu lingkaran berisi ikon tab aktif ----
                    Positioned.fill(
                      child: Opacity(
                        opacity: pillOpacity,
                        child: IgnorePointer(
                          ignoring: f < 0.6,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              widget.collapsed.value = false;
                            },
                            child: Center(
                              child: VyIcon(_iconsOn[current],
                                  size: 26, color: AuColors.text),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    });
  }

  Widget _tabItem(int i, String label, int current) {
    // kedekatan puck ke tab ini: 1 tepat di atasnya, 0 jauh
    final near = (1 - (_pos.value - i).abs()).clamp(0.0, 1.0).toDouble();
    final color = Color.lerp(AuColors.muted, AuColors.text, near)!;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        VyIcon(near > 0.5 ? _iconsOn[i] : _icons[i], size: 26, color: color),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: AuText.label.copyWith(color: color),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Mini player
// ---------------------------------------------------------------------------
class AuMiniPlayer extends StatefulWidget {
  const AuMiniPlayer({super.key, required this.state});
  final MiniPlayerState state;

  @override
  State<AuMiniPlayer> createState() => _AuMiniPlayerState();
}

class _AuMiniPlayerState extends State<AuMiniPlayer>
    with SingleTickerProviderStateMixin {
  static const double _h = 64;
  static const double _swipeThreshold = 80;

  late final AnimationController _snap;
  double _dx = 0;

  @override
  void initState() {
    super.initState();
    _snap = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        if (mounted) setState(() => _dx = _snap.value);
      });
  }

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  void _settle(double velocity) {
    _snap.value = _dx;
    _snap.animateWith(SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 380, damping: 26),
      _dx,
      0,
      velocity,
    ));
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final player = context.read<StreamBeatsPlayerCubit>().streambeatsPlayer;
    if (_dx < -_swipeThreshold || v < -600) {
      HapticFeedback.mediumImpact();
      player.skipToNext();
    } else if (_dx > _swipeThreshold || v > 600) {
      HapticFeedback.mediumImpact();
      player.skipToPrevious();
    }
    _settle(v);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final track = s.track!;
    final thumb = track.thumbnail.urlLow ?? track.thumbnail.url;
    final artists = track.artists.map((a) => a.name).join(', ');
    final fade = (1 - (_dx.abs() / 320)).clamp(0.65, 1.0).toDouble();

    return Transform.translate(
      offset: Offset(_dx, 0),
      child: Opacity(
        opacity: fade,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            context.read<PlayerOverlayCubit>().showPlayer();
          },
          onHorizontalDragStart: (_) => _snap.stop(),
          onHorizontalDragUpdate: (d) =>
              setState(() => _dx += d.delta.dx * 0.85),
          onHorizontalDragEnd: _onDragEnd,
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) < -200) {
              HapticFeedback.lightImpact();
              context.read<PlayerOverlayCubit>().showPlayer();
            }
          },
          child: SizedBox(
            height: _h,
            child: AuGlass(
              radius: AuRadius.pill,
              child: Stack(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 14),
                      _AuRecord(
                        size: 44,
                        imageUrl: thumb,
                        fallbackUrl: track.thumbnail.url,
                        trackKey: track.id,
                        isPlaying: s.isPlaying,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 320),
                          switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0.08, 0),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: Column(
                            key: ValueKey(track.id),
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AuText.itemSmall.copyWith(fontSize: 15),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                artists,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: AuText.caption,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const PlayerLikeButton(),
                      _AuPlayButton(state: s),
                      _AuTap(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          context
                              .read<StreamBeatsPlayerCubit>()
                              .streambeatsPlayer
                              .skipToNext();
                        },
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: VyIcon('next',
                                size: 26, color: AuColors.text),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ),
                  // garis progres 2 dp di tepi atas, terpotong sudut kapsul
                  const Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 2,
                    child: _AuProgress(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol putar 38 dp: lingkaran tinta dengan ikon gelap (aksen netral).
class _AuPlayButton extends StatelessWidget {
  const _AuPlayButton({required this.state});
  final MiniPlayerState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final player = context.read<StreamBeatsPlayerCubit>().streambeatsPlayer;

    Widget inner;
    VoidCallback? onTap;
    if (s.isLoading || s.isResolving) {
      inner = const SizedBox.square(
        dimension: 18,
        child: CircularProgressIndicator(
            strokeWidth: 2.2, color: AuColors.onAccent),
      );
    } else if (s.isCompleted) {
      inner = const VyIcon('repeat', size: 20, color: AuColors.onAccent);
      onTap = () {
        HapticFeedback.mediumImpact();
        player.rewind();
      };
    } else {
      inner = VyIcon(s.isPlaying ? 'pause' : 'play',
          size: 20, color: AuColors.onAccent);
      onTap = () {
        HapticFeedback.lightImpact();
        s.isPlaying ? player.pause() : player.play();
      };
    }

    return _AuTap(
      onTap: onTap ?? () {},
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
                shape: BoxShape.circle, color: AuColors.accent),
            child: Center(child: inner),
          ),
        ),
      ),
    );
  }
}

/// Tekan = mengecil sedikit (pegas cepat).
class _AuTap extends StatefulWidget {
  const _AuTap({required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;

  @override
  State<_AuTap> createState() => _AuTapState();
}

class _AuTapState extends State<_AuTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.88 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// Garis progres tipis: jalur putih 12 %, isi tinta.
class _AuProgress extends StatefulWidget {
  const _AuProgress();

  @override
  State<_AuProgress> createState() => _AuProgressState();
}

class _AuProgressState extends State<_AuProgress> {
  late final Stream<ProgressBarStreams> _stream =
      context.read<StreamBeatsPlayerCubit>().progressStreams;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ProgressBarStreams>(
      stream: _stream,
      builder: (context, snapshot) {
        var f = 0.0;
        final d = snapshot.data;
        if (d != null && d.duration != Duration.zero) {
          f = (d.position.inMilliseconds / d.duration.inMilliseconds)
              .clamp(0.0, 1.0)
              .toDouble();
        }
        return Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: Colors.white.withValues(alpha: 0.12)),
            ),
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: f,
                child: const ColoredBox(color: AuColors.accent),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Piringan berputar (sampul sebagai piringan hitam, satu putaran per 14 detik)
// ---------------------------------------------------------------------------
class _AuRecord extends StatefulWidget {
  const _AuRecord({
    required this.size,
    required this.imageUrl,
    required this.fallbackUrl,
    required this.trackKey,
    required this.isPlaying,
  });

  final double size;
  final String imageUrl;
  final String fallbackUrl;
  final String trackKey;
  final bool isPlaying;

  @override
  State<_AuRecord> createState() => _AuRecordState();
}

class _AuRecordState extends State<_AuRecord>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rot;

  @override
  void initState() {
    super.initState();
    _rot = AnimationController(vsync: this, duration: const Duration(seconds: 14));
    if (widget.isPlaying) _rot.repeat();
  }

  @override
  void didUpdateWidget(covariant _AuRecord old) {
    super.didUpdateWidget(old);
    if (old.isPlaying != widget.isPlaying) {
      if (widget.isPlaying) {
        _rot.repeat(); // lanjut dari sudut terakhir
      } else {
        _rot.stop(); // berhenti di sudut sekarang
      }
    }
  }

  @override
  void dispose() {
    _rot.dispose();
    super.dispose();
  }

  Widget _image(String url, String fallback) => Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback.isNotEmpty && fallback != url
            ? Image.network(
                fallback,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const ColoredBox(color: AuColors.surfaceHigh),
              )
            : const ColoredBox(color: AuColors.surfaceHigh),
      );

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return ValueListenableBuilder<double>(
      valueListenable: ArtworkAnchors.discOpacity,
      builder: (context, o, child) => Opacity(opacity: o, child: child),
      child: SizedBox.square(
        key: ArtworkAnchors.disc,
        dimension: size,
        child: RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AuColors.surfaceHigh,
              border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
            ),
            child: ClipOval(
              child: RotationTransition(
                turns: _rot,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  switchInCurve: Curves.easeOutCubic,
                  child: SizedBox.square(
                    key: ValueKey(widget.trackKey),
                    dimension: size,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _image(widget.imageUrl, widget.fallbackUrl),
                        const CustomPaint(painter: _GroovePainter()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hiasan piringan: dua cincin alur, label gelap, lubang poros (spesifikasi
/// Auvalys: cincin 0,72 r dan 0,54 r, label 0,24 r, poros 0,09 r).
class _GroovePainter extends CustomPainter {
  const _GroovePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) / 2;
    final c = Offset(size.width / 2, size.height / 2);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawCircle(
        c, r * 0.72, stroke..color = Colors.black.withValues(alpha: 0.20));
    canvas.drawCircle(
        c, r * 0.54, stroke..color = Colors.black.withValues(alpha: 0.14));
    canvas.drawCircle(
        c, r * 0.24, Paint()..color = Colors.black.withValues(alpha: 0.55));
    canvas.drawCircle(
        c, r * 0.24, stroke..color = Colors.white.withValues(alpha: 0.30));
    canvas.drawCircle(c, r * 0.09, Paint()..color = const Color(0xFF111113));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
