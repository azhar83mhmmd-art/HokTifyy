import 'dart:ui' show FontFeature;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:streambeats/blocs/media_player/streambeats_player_cubit.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/core/widgets/vynora_ui.dart';
import 'package:streambeats/services/player/player_engine.dart';
import 'package:streambeats/utils/load_image.dart';

/// Panel Antrean: daftar lagu yang sedang dan akan diputar.
///
/// Tombol yang butuh operasi antrean khusus aplikasi hanya muncul bila
/// callback-nya diberikan, supaya tidak ada tombol yang tidak berfungsi:
///  - [onClear]   -> tombol "Kosongkan"
///  - [onReorder] -> seret-dan-lepas di mode "Ubah"
///  - [onRemove]  -> tombol hapus per lagu di mode "Ubah"
class VynoraQueueSheet extends StatefulWidget {
  const VynoraQueueSheet({
    super.key,
    this.sourceLabel,
    this.onClear,
    this.onReorder,
    this.onRemove,
  });

  final String? sourceLabel;
  final Future<void> Function()? onClear;
  final Future<void> Function(int oldIndex, int newIndex)? onReorder;
  final Future<void> Function(int index)? onRemove;

  static Future<void> show(
    BuildContext context, {
    String? sourceLabel,
    Future<void> Function()? onClear,
    Future<void> Function(int oldIndex, int newIndex)? onReorder,
    Future<void> Function(int index)? onRemove,
  }) {
    // BuildContext bloc harus dibawa masuk ke sheet.
    final cubit = context.read<StreamBeatsPlayerCubit>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTheme.darkSlate,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: FractionallySizedBox(
          heightFactor: 0.92,
          child: VynoraQueueSheet(
            sourceLabel: sourceLabel,
            onClear: onClear,
            onReorder: onReorder,
            onRemove: onRemove,
          ),
        ),
      ),
    );
  }

  @override
  State<VynoraQueueSheet> createState() => _VynoraQueueSheetState();
}

class _VynoraQueueSheetState extends State<VynoraQueueSheet> {
  static const _rowHeight = 72.0;
  final _scroll = ScrollController();
  bool _editing = false;
  bool _didScroll = false;

  bool get _canEdit => widget.onReorder != null || widget.onRemove != null;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static String _clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

  static String _dur(Duration? d) {
    if (d == null) return '';
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final player = context.read<StreamBeatsPlayerCubit>().streambeatsPlayer;
    return StreamBuilder<List<MediaItem>>(
      stream: player.queue,
      initialData: player.queue.valueOrNull,
      builder: (context, qSnap) {
        final queue = qSnap.data ?? const <MediaItem>[];
        return StreamBuilder<MediaItem?>(
          stream: player.mediaItem,
          initialData: player.mediaItem.valueOrNull,
          builder: (context, mSnap) {
            final current = mSnap.data;
            final idx = current == null
                ? -1
                : queue.indexWhere((e) => e.id == current.id);

            // Perkiraan jam selesai tiap lagu berikutnya.
            final now = DateTime.now();
            final pos = player.playbackState.valueOrNull?.position ?? Duration.zero;
            var cursor = now;
            if (idx >= 0 && current?.duration != null) {
              final left = current!.duration! - pos;
              cursor = now.add(left.isNegative ? Duration.zero : left);
            }
            final starts = <int, DateTime>{};
            for (var i = idx + 1; i < queue.length; i++) {
              cursor = cursor.add(queue[i].duration ?? Duration.zero);
              starts[i] = cursor;
            }
            final finishAt = starts.isEmpty ? cursor : starts[queue.length - 1]!;

            if (!_didScroll && idx > 0) {
              _didScroll = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scroll.hasClients) {
                  _scroll.jumpTo((idx * _rowHeight)
                      .clamp(0.0, _scroll.position.maxScrollExtent));
                }
              });
            }

            return Column(
              children: [
                _header(queue.length, finishAt),
                const SizedBox(height: 14),
                _modeButtons(player),
                const SizedBox(height: 10),
                Expanded(
                  child: queue.isEmpty
                      ? const Center(
                          child: Text('Antrean kosong',
                              style: TextStyle(fontSize: 15, color: AppTheme.mutedGray)))
                      : _list(player, queue, idx, starts),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _header(int count, DateTime finishAt) {
    final sub = [
      if (widget.sourceLabel != null && widget.sourceLabel!.isNotEmpty)
        widget.sourceLabel!,
      '$count lagu',
      'Selesai pukul ${_clock(finishAt)}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Antrean',
                    style: TextStyle(
                        fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
                const SizedBox(height: 2),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, color: AppTheme.mutedGray)),
              ],
            ),
          ),
          if (widget.onClear != null)
            TextButton(
              onPressed: () async {
                HapticFeedback.mediumImpact();
                await widget.onClear!();
              },
              child: const Text('Kosongkan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          if (_canEdit)
            TextButton(
              onPressed: () => setState(() => _editing = !_editing),
              child: Text(_editing ? 'Selesai' : 'Ubah',
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.vynoraAccent)),
            ),
        ],
      ),
    );
  }

  Widget _modeButtons(dynamic player) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        Expanded(
          child: StreamBuilder<bool>(
            stream: player.shuffleMode as Stream<bool>,
            builder: (context, s) {
              final on = s.data ?? false;
              return _ModeButton(
                icon: Icons.shuffle_rounded,
                label: 'Acak',
                active: on,
                onTap: () {
                  HapticFeedback.selectionClick();
                  player.shuffle(!on);
                },
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StreamBuilder<LoopMode>(
            stream: player.loopMode as Stream<LoopMode>,
            builder: (context, s) {
              final m = s.data ?? LoopMode.off;
              return _ModeButton(
                icon: m == LoopMode.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                label: switch (m) {
                  LoopMode.off => 'Ulangi',
                  LoopMode.one => 'Ulangi satu',
                  LoopMode.all => 'Ulangi semua',
                },
                active: m != LoopMode.off,
                onTap: () {
                  HapticFeedback.selectionClick();
                  player.setLoopMode(switch (m) {
                    LoopMode.off => LoopMode.all,
                    LoopMode.all => LoopMode.one,
                    LoopMode.one => LoopMode.off,
                  });
                },
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _list(dynamic player, List<MediaItem> queue, int idx,
      Map<int, DateTime> starts) {
    final reorderable = _editing && widget.onReorder != null;

    Widget row(int i) {
      final item = queue[i];
      final isCurrent = i == idx;
      final art = item.artUri?.toString();
      return Material(
        key: ValueKey('${item.id}#$i'),
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: _editing
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  player.skipToQueueItem(i);
                },
          child: Container(
            height: _rowHeight,
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: isCurrent
                  ? Colors.white.withValues(alpha: 0.09)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(children: [
              if (reorderable)
                ReorderableDragStartListener(
                  index: i,
                  child: const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.drag_indicator_rounded, color: AppTheme.mutedGray),
                  ),
                ),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: Stack(fit: StackFit.expand, children: [
                    (art == null || art.isEmpty)
                        ? const ColoredBox(color: AppTheme.deepCharcoal)
                        : LoadImageCached(imageUrl: art, fallbackUrl: art, fit: BoxFit.cover),
                    if (isCurrent)
                      ColoredBox(
                        color: Colors.black.withValues(alpha: 0.45),
                        child: Center(
                          child: StreamBuilder<bool>(
                            stream: player.engine.playingStream as Stream<bool>,
                            builder: (context, s) => VynoraWaveform(
                              playing: s.data ?? false,
                              color: Colors.white,
                              height: 20,
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if ((item.artist ?? '').isNotEmpty) item.artist!,
                        if (item.duration != null) _dur(item.duration),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, color: AppTheme.mutedGray),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_editing && widget.onRemove != null)
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline_rounded,
                      color: AppTheme.mutedGray),
                  onPressed: () async {
                    HapticFeedback.selectionClick();
                    await widget.onRemove!(i);
                  },
                )
              else if (isCurrent)
                const Text('Sekarang',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700))
              else if (starts[i] != null)
                Text(_clock(starts[i]!),
                    style: const TextStyle(
                        fontSize: 15,
                        color: AppTheme.mutedGray,
                        fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        ),
      );
    }

    final pad = EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 24);

    if (reorderable) {
      return ReorderableListView.builder(
        scrollController: _scroll,
        padding: pad,
        buildDefaultDragHandles: false,
        itemCount: queue.length,
        onReorder: (o, n) async {
          if (n > o) n -= 1;
          HapticFeedback.mediumImpact();
          await widget.onReorder!(o, n);
        },
        itemBuilder: (_, i) => row(i),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: pad,
      itemExtent: _rowHeight + 2,
      itemCount: queue.length,
      itemBuilder: (_, i) => row(i),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            color: active
                ? AppTheme.vynoraAccent.withValues(alpha: 0.28)
                : Colors.white.withValues(alpha: 0.10),
            border: Border.all(
                color: active
                    ? AppTheme.vynoraAccent.withValues(alpha: 0.7)
                    : Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 22, color: active ? AppTheme.softWhite : Colors.white),
            const SizedBox(width: 8),
            Text(label,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}
