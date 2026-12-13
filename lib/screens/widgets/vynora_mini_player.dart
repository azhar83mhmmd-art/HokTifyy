import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:streambeats/blocs/media_player/streambeats_player_cubit.dart';
import 'package:streambeats/blocs/mini_player/mini_player_cubit.dart';
import 'package:streambeats/core/island/island_bridge.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/core/widgets/vynora_ui.dart';
import 'package:streambeats/screens/screen/player_screen.dart' show PlayerLikeButton;
import 'package:streambeats/utils/load_image.dart';
import 'package:streambeats/utils/pallete_generator.dart';

/// Mini player kaca yang melayang di atas navigasi bawah.
///
/// Letakkan di Stack kerangka aplikasi, mis.
/// `Positioned(left: 0, right: 0, bottom: navBarHeight, child: VynoraMiniPlayer(onOpen: ...))`.
/// Beri ruang bawah [VynoraMiniPlayer.height] + 12 pada daftar agar konten tidak tertutup.
class VynoraMiniPlayer extends StatefulWidget {
  const VynoraMiniPlayer({super.key, required this.onOpen});

  /// Dipanggil saat mini player diketuk (buka halaman pemutar).
  final VoidCallback onOpen;

  static const double height = 68;

  @override
  State<VynoraMiniPlayer> createState() => _VynoraMiniPlayerState();
}

class _VynoraMiniPlayerState extends State<VynoraMiniPlayer> {
  Color? _tint;
  String? _tintFor;

  @override
  void initState() {
    super.initState();
    // Dynamic Island ikut menyinkronkan lagu begitu mini player ada.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      IslandController.instance
          .attach(context.read<StreamBeatsPlayerCubit>().streambeatsPlayer);
    });
  }

  Future<void> _loadTint(String? url) async {
    if (url == null || url.isEmpty || url == _tintFor) return;
    _tintFor = url;
    try {
      final p = await getPalleteFromImage(url);
      if (!mounted || _tintFor != url) return;
      setState(() => _tint = p.darkVibrantColor?.color ?? p.dominantColor?.color);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final player = context.read<StreamBeatsPlayerCubit>().streambeatsPlayer;
    return StreamBuilder<MediaItem?>(
      stream: player.mediaItem,
      initialData: player.mediaItem.valueOrNull,
      builder: (context, snap) {
        final item = snap.data;
        if (item == null) return const SizedBox.shrink();
        final art = item.artUri?.toString();
        _loadTint(art);
        final tint = _tint;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              widget.onOpen();
            },
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -300) player.skipToNext();
              if (v > 300) player.skipToPrevious();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              height: VynoraMiniPlayer.height,
              child: VynoraGlassCard(
                radius: 34,
                blur: 24,
                tint: tint,
                padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                child: Row(children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: ClipRRect(
                      key: ValueKey(item.id),
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 50,
                        height: 50,
                        child: (art == null || art.isEmpty)
                            ? const ColoredBox(color: AppTheme.deepCharcoal)
                            : LoadImageCached(
                                imageUrl: art, fallbackUrl: art, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Column(
                        key: ValueKey('t${item.id}'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                          Text(item.artist ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14, color: AppTheme.mutedGray)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 44, height: 44, child: PlayerLikeButton()),
                  _PlayButton(player: player),
                  IconButton(
                    iconSize: 30,
                    icon: const Icon(Icons.skip_next_rounded),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      player.skipToNext();
                    },
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.player});
  final dynamic player;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MiniPlayerCubit, MiniPlayerState>(
      builder: (context, state) {
        if (state.isLoading || state.isResolving) {
          return const SizedBox(
            width: 48,
            height: 48,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          );
        }
        IconData icon;
        VoidCallback onTap;
        if (state.isCompleted) {
          icon = Icons.replay_rounded;
          onTap = () {
            player.seek(Duration.zero);
            player.play();
          };
        } else if (state.hasError) {
          icon = Icons.error_outline_rounded;
          onTap = () => player.play();
        } else if (state.isPlaying) {
          icon = Icons.pause_rounded;
          onTap = () => player.pause();
        } else {
          icon = Icons.play_arrow_rounded;
          onTap = () => player.play();
        }
        return IconButton(
          iconSize: 34,
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(icon, key: ValueKey(icon)),
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            onTap();
          },
        );
      },
    );
  }
}
