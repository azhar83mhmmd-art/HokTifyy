import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'dart:math' as math;
import 'dart:ui';
import 'package:streambeats/blocs/media_player/streambeats_player_cubit.dart';
import 'package:streambeats/core/adapters/track_adapter.dart';
import 'package:streambeats/l10n/app_localizations.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:streambeats/services/player/player_engine.dart';

import 'song_tile.dart';
import 'package:streambeats/utils/load_image.dart';
import 'more_bottom_sheet.dart';

class _UpNextStyles {
  static final headerTextStyle = Default_Theme.secondoryTextStyleMedium.merge(
    TextStyle(
        color: Default_Theme.primaryColor2.withValues(alpha: 0.9),
        fontSize: 14,
        fontWeight: FontWeight.w600),
  );
  static final queueCountStyle = Default_Theme.secondoryTextStyleMedium.merge(
    TextStyle(
        color: Colors.white.withValues(alpha: 0.7),
        fontSize: 13,
        fontWeight: FontWeight.w500),
  );
  static const panelBorderRadius =
      BorderRadius.only(
      topLeft: Radius.circular(28), topRight: Radius.circular(28));
  static const desktopBorderRadius = BorderRadius.all(Radius.circular(25));
}

class UpNextPanelController {
  VoidCallback? _toggleListener;
  VoidCallback? _collapseListener;
  bool Function()? _isExpandedGetter;

  bool get isExpanded => _isExpandedGetter?.call() ?? false;

  void toggle() => _toggleListener?.call();

  bool collapse() {
    if (isExpanded) {
      _collapseListener?.call();
      return true;
    }
    return false;
  }

  void _attach(
      {required VoidCallback toggle,
      required VoidCallback collapse,
      required bool Function() isExpanded}) {
    _toggleListener = toggle;
    _collapseListener = collapse;
    _isExpandedGetter = isExpanded;
  }

  void _detach() {
    _toggleListener = null;
    _collapseListener = null;
    _isExpandedGetter = null;
  }
}

class UpNextPanel extends StatefulWidget {
  const UpNextPanel({
    super.key,
    required this.peekHeight,
    required this.parentHeight,
    this.isDesktopMode = false,
    this.startExpanded = false,
    this.canBeHidden = false,
    this.controller,
  });

  final double peekHeight;
  final double parentHeight;
  final bool isDesktopMode;
  final bool startExpanded;
  final bool canBeHidden;
  final UpNextPanelController? controller;

  @override
  State<UpNextPanel> createState() => _UpNextPanelState();
}

class _UpNextPanelState extends State<UpNextPanel> {
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  late bool _isExpanded;
  double _minSheetSize = 0.1;
  double _maxSheetSize = 0.9;
  late final StreamBeatsPlayerCubit _playerCubit;

  @override
  void initState() {
    super.initState();
    _playerCubit = context.read<StreamBeatsPlayerCubit>();
    _isExpanded = widget.startExpanded;

    widget.controller?._attach(
      toggle: _toggleSheet,
      collapse: _collapseSheet,
      isExpanded: () => _isExpanded,
    );

    _sheetController.addListener(_updateExpandedState);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateSheetSizes();
  }

  @override
  void didUpdateWidget(UpNextPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.parentHeight != widget.parentHeight ||
        oldWidget.peekHeight != widget.peekHeight) {
      _updateSheetSizes();
    }
  }

  void _updateSheetSizes() {
    final minSize = widget.canBeHidden
        ? 0.0
        : (widget.parentHeight > 0
            ? (widget.peekHeight / widget.parentHeight)
            : 0.1);

    final safeTopOffset = MediaQuery.of(context).padding.top + 8.0;
    final maxSize = widget.parentHeight > 0
        ? ((widget.parentHeight - safeTopOffset) / widget.parentHeight)
            .clamp(minSize + 0.1, math.max<double>(0.98, minSize + 0.15))
        : 0.95;

    if (minSize != _minSheetSize || maxSize != _maxSheetSize) {
      setState(() {
        _minSheetSize = minSize;
        _maxSheetSize = maxSize;
      });
    }
  }

  void _updateExpandedState() {
    final nowExpanded = _sheetController.size > _minSheetSize + 0.1;
    if (nowExpanded != _isExpanded) {
      setState(() => _isExpanded = nowExpanded);
    }
  }

  @override
  void dispose() {
    widget.controller?._detach();
    _sheetController.removeListener(_updateExpandedState);
    _sheetController.dispose();
    super.dispose();
  }

  void _toggleSheet() {
    if (_sheetController.size < _minSheetSize + 0.1) {
      _sheetController.animateTo(_maxSheetSize,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutExpo);
    } else {
      _collapseSheet();
    }
  }

  void _collapseSheet() {
    _sheetController.animateTo(_minSheetSize,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOutExpo);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isDesktopMode) {
      return _DesktopLayout(playerCubit: _playerCubit);
    }

    return MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: DraggableScrollableSheet(
        controller: _sheetController,
        initialChildSize: widget.startExpanded ? _maxSheetSize : _minSheetSize,
        minChildSize: _minSheetSize,
        maxChildSize: _maxSheetSize,
        snap: true,
        snapAnimationDuration: const Duration(milliseconds: 250),
        builder: (context, scrollController) {
          return _PanelContent(
            peekHeight: widget.peekHeight,
            isExpanded: _isExpanded,
            onHeaderTap: _toggleSheet,
            scrollController: scrollController,
            playerCubit: _playerCubit,
            sheetController: _sheetController,
            minSize: _minSheetSize,
            maxSize: _maxSheetSize,
          );
        },
      ),
    );
  }
}

class _PanelContent extends StatelessWidget {
  final double peekHeight;
  final bool isExpanded;
  final VoidCallback onHeaderTap;
  final ScrollController scrollController;
  final StreamBeatsPlayerCubit playerCubit;
  final DraggableScrollableController sheetController;
  final double minSize;
  final double maxSize;

  const _PanelContent({
    required this.peekHeight,
    required this.isExpanded,
    required this.onHeaderTap,
    required this.scrollController,
    required this.playerCubit,
    required this.sheetController,
    required this.minSize,
    required this.maxSize,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: ClipRRect(
          borderRadius: _UpNextStyles.panelBorderRadius,
          child: BackdropFilter(
            filter: ImageFilter.blur(
                sigmaX: isExpanded ? 25 : 0, sigmaY: isExpanded ? 25 : 0),
            child: Container(
              decoration: BoxDecoration(
                color: isExpanded
                    ? const Color(0xF2261E26)
                    : Colors.transparent,
                borderRadius: _UpNextStyles.panelBorderRadius,
                border: !isExpanded ? null : Border(
                    top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.1),
                        width: 0.5)),
              ),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: onHeaderTap,
                    behavior: HitTestBehavior.opaque,
                    child: SizedBox(
                      height: peekHeight - 0.5,
                      child: _CompactHeader(isExpanded: isExpanded),
                    ),
                  ),
                  Expanded(
                    child: AnimatedBuilder(
                      animation: sheetController,
                      builder: (context, child) {
                        final currentSize = sheetController.isAttached
                            ? sheetController.size
                            : minSize;
                        final progress =
                            ((currentSize - minSize) / (maxSize - minSize))
                                .clamp(0.0, 1.0);
                        final opacity = progress < 0.15
                            ? 0.0
                            : ((progress - 0.15) / 0.35).clamp(0.0, 1.0);

                        return IgnorePointer(
                          ignoring: opacity == 0.0,
                          child: Opacity(opacity: opacity, child: child),
                        );
                      },
                      child: CustomScrollView(
                        controller: scrollController,
                        physics: const ClampingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                              child: _QueueInfoRow(playerCubit: playerCubit)),
                          _SongListSliver(
                              playerCubit: playerCubit,
                              scrollController: scrollController),
                          SliverToBoxAdapter(
                              child: SizedBox(
                                  height:
                                      MediaQuery.of(context).padding.bottom +
                                          20)),
                        ],
                      ),
                    ),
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

class _CompactHeader extends StatelessWidget {
  final bool isExpanded;
  const _CompactHeader({required this.isExpanded});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (isExpanded) {
      return Align(
        alignment: Alignment.topCenter,
        child: Container(
          margin: const EdgeInsets.only(top: 10),
          width: 46,
          height: 6,
          decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(3)),
        ),
      );
    }
    final player = context.read<StreamBeatsPlayerCubit>().streambeatsPlayer;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      padding: const EdgeInsets.only(left: 10, right: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: StreamBuilder<List<MediaItem>>(
              stream: player.queue,
              builder: (context, q) => StreamBuilder<MediaItem?>(
                stream: player.mediaItem,
                builder: (context, m) {
                  final list = q.data ?? const <MediaItem>[];
                  final i = list.indexWhere((e) => e.id == m.data?.id);
                  final item =
                      i >= 0 && i + 1 < list.length ? list[i + 1] : null;
                  final next = item?.title;
                  final art = item?.artUri?.toString() ?? '';
                  final info = Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Setelah ini', style: _UpNextStyles.queueCountStyle),
                      Text(next ?? l10n.upNextTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _UpNextStyles.headerTextStyle),
                    ],
                  );
                  return Row(
                    children: [
                      if (art.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox.square(
                            dimension: 42,
                            child: LoadImageCached(
                                imageUrl: art,
                                fallbackUrl: art,
                                fit: BoxFit.cover),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(child: info),
                      Container(width: 1, height: 30, color: Colors.white24),
                    ],
                  );
                },
              ),
            ),
          ),
          StreamBuilder<bool>(
            stream: player.shuffleMode,
            builder: (context, s) => IconButton(
              tooltip: l10n.tooltipShuffle,
              onPressed: () => player.shuffle(!(s.data ?? false)),
              icon: Icon(CupertinoIcons.shuffle,
                  color: (s.data ?? false) ? Colors.white : Colors.white38),
            ),
          ),
          StreamBuilder(
            stream: player.loopMode,
            builder: (context, s) {
              final mode = s.data?.name ?? 'off';
              return IconButton(
                tooltip: 'Ulangi',
                onPressed: () => player.setLoopMode(mode == 'off'
                    ? LoopMode.all
                    : mode == 'all'
                        ? LoopMode.one
                        : LoopMode.off),
                icon: Icon(
                    mode == 'one'
                        ? CupertinoIcons.repeat_1
                        : CupertinoIcons.repeat,
                    color: mode == 'off' ? Colors.white38 : Colors.white),
              );
            },
          ),
        ],
      ),
    );
  }
}

final ValueNotifier<bool> _editQueue = ValueNotifier(false);

String _clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

String _length(Duration? d) => d == null
    ? ''
    : '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Perkiraan jam mulai tiap lagu setelah lagu aktif, plus jam selesai.
(Map<int, DateTime>, DateTime?) _schedule(
    List<MediaItem> list, int current, DateTime startedAt) {
  final starts = <int, DateTime>{};
  if (current < 0) return (starts, null);
  final first = list[current].duration;
  if (first == null) return (starts, null);
  var t = startedAt.add(first);
  for (var i = current + 1; i < list.length; i++) {
    starts[i] = t;
    final d = list[i].duration;
    if (d == null) return (starts, null);
    t = t.add(d);
  }
  return (starts, t);
}

class _QueueInfoRow extends StatelessWidget {
  final StreamBeatsPlayerCubit playerCubit;
  const _QueueInfoRow({required this.playerCubit});

  Widget _textButton(String label, VoidCallback onTap) => TextButton(
        onPressed: onTap,
        child: Text(label,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700)),
      );

  Widget _pill(IconData icon, String label, bool on, VoidCallback onTap) =>
      Expanded(
        child: Material(
          color: Colors.white.withValues(alpha: on ? 0.28 : 0.11),
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: SizedBox(
              height: 46,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final player = playerCubit.streambeatsPlayer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Antrean',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w800)),
                    StreamBuilder<List<MediaItem>>(
                      stream: player.queue,
                      builder: (context, q) => StreamBuilder<MediaItem?>(
                        stream: player.mediaItem,
                        builder: (context, m) {
                          final list = q.data ?? const <MediaItem>[];
                          final i = list.indexWhere((e) => e.id == m.data?.id);
                          final end = _schedule(list, i, DateTime.now()).$2;
                          return Text(
                              end == null
                                  ? '${list.length} lagu'
                                  : 'Selesai pukul ${_clock(end)}',
                              style: _UpNextStyles.queueCountStyle);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              _textButton('Kosongkan', player.clearQueue),
              ValueListenableBuilder<bool>(
                valueListenable: _editQueue,
                builder: (context, edit, _) => _textButton(
                    edit ? 'Selesai' : 'Ubah', () => _editQueue.value = !edit),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              StreamBuilder<bool>(
                stream: player.shuffleMode,
                builder: (context, s) {
                  final on = s.data ?? false;
                  return _pill(CupertinoIcons.shuffle, 'Acak', on,
                      () => player.shuffle(!on));
                },
              ),
              const SizedBox(width: 10),
              StreamBuilder(
                stream: player.loopMode,
                builder: (context, s) {
                  final mode = s.data?.name ?? 'off';
                  return _pill(
                      mode == 'one'
                          ? CupertinoIcons.repeat_1
                          : CupertinoIcons.repeat,
                      'Ulangi',
                      mode != 'off',
                      () => player.setLoopMode(mode == 'off'
                          ? LoopMode.all
                          : mode == 'all'
                              ? LoopMode.one
                              : LoopMode.off));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DesktopLayout extends StatelessWidget {
  final StreamBeatsPlayerCubit playerCubit;
  const _DesktopLayout({required this.playerCubit});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: _UpNextStyles.desktopBorderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1), width: 0.5),
            ),
            child: Column(
              children: [
                const SizedBox(height: 16),
                const _CompactHeader(isExpanded: true),
                _QueueInfoRow(playerCubit: playerCubit),
                Expanded(child: _DesktopSongList(playerCubit: playerCubit)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopSongList extends StatefulWidget {
  final StreamBeatsPlayerCubit playerCubit;
  const _DesktopSongList({required this.playerCubit});

  @override
  State<_DesktopSongList> createState() => _DesktopSongListState();
}

class _DesktopSongListState extends State<_DesktopSongList> {
  final ScrollController _scrollController = ScrollController();
  String? _lastPlayingId;
  static const double _itemHeight = 70.0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrentSong(List<MediaItem> queue, String currentId) {
    final index = queue.indexWhere((item) => item.id == currentId);
    if (index == -1) {
      return;
    }

    final targetOffset =
        math.max(0.0, (index * _itemHeight) - (_itemHeight * 1.5));
    final clampedOffset =
        targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent);

    _scrollController.animateTo(clampedOffset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MediaItem>>(
      stream: widget.playerCubit.streambeatsPlayer.queue,
      builder: (context, queueSnapshot) {
        if (!queueSnapshot.hasData) {
          return const Center(
              child: CircularProgressIndicator(
                  color: Default_Theme.primaryColor2));
        }
        final queue = queueSnapshot.data!;

        return StreamBuilder<MediaItem?>(
          stream: widget.playerCubit.streambeatsPlayer.mediaItem,
          builder: (context, mediaSnapshot) {
            final currentId = mediaSnapshot.data?.id;
            if (currentId != null && currentId != _lastPlayingId) {
              _lastPlayingId = currentId;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scrollController.hasClients) {
                  _scrollToCurrentSong(queue, currentId);
                }
              });
            }

            final seenIds = <String>{};
            final uniqueQueue =
                queue.where((m) => seenIds.add(m.id)).toList(growable: false);

            return ReorderableListView.builder(
              scrollController: _scrollController,
              physics: const BouncingScrollPhysics(),
              itemCount: uniqueQueue.length,
              onReorder: widget.playerCubit.streambeatsPlayer.moveQueueItem,
              buildDefaultDragHandles: false,
              itemBuilder: (context, index) {
                return _QueueItem(
                  key: ValueKey('desktop_${uniqueQueue[index].id}'),
                  mediaItem: uniqueQueue[index],
                  index: index,
                  playerCubit: widget.playerCubit,
                  isDesktop: true,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _SongListSliver extends StatefulWidget {
  final StreamBeatsPlayerCubit playerCubit;
  final ScrollController scrollController;
  const _SongListSliver(
      {required this.playerCubit, required this.scrollController});

  @override
  State<_SongListSliver> createState() => _SongListSliverState();
}

class _SongListSliverState extends State<_SongListSliver> {
  String? _lastPlayingId;
  DateTime _startedAt = DateTime.now();
  static const double _itemHeight = 84.0;
  static const double _headerOffset = 134.0;

  void _scrollToCurrentSong(List<MediaItem> queue, String currentId) {
    if (!widget.scrollController.hasClients) {
      return;
    }
    final index = queue.indexWhere((item) => item.id == currentId);
    if (index == -1) {
      return;
    }

    final targetOffset = math.max(
        0.0, _headerOffset + (index * _itemHeight) - (_itemHeight * 1.5));
    final clampedOffset = targetOffset.clamp(
        0.0, widget.scrollController.position.maxScrollExtent);

    widget.scrollController.animateTo(clampedOffset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MediaItem>>(
      stream: widget.playerCubit.streambeatsPlayer.queue,
      builder: (context, queueSnapshot) {
        if (!queueSnapshot.hasData) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        final queue = queueSnapshot.data!;

        return StreamBuilder<MediaItem?>(
          stream: widget.playerCubit.streambeatsPlayer.mediaItem,
          builder: (context, mediaSnapshot) {
            final currentId = mediaSnapshot.data?.id;
            if (currentId != null && currentId != _lastPlayingId) {
              _lastPlayingId = currentId;
              _startedAt = DateTime.now();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _scrollToCurrentSong(queue, currentId);
              });
            }

            final seenIds = <String>{};
            final uniqueQueue =
                queue.where((m) => seenIds.add(m.id)).toList(growable: false);

            final current = uniqueQueue.indexWhere((e) => e.id == currentId);
            final starts = _schedule(uniqueQueue, current, _startedAt).$1;

            return SliverReorderableList(
              itemCount: uniqueQueue.length,
              onReorder: widget.playerCubit.streambeatsPlayer.moveQueueItem,
              itemBuilder: (context, index) {
                final item = uniqueQueue[index];
                return _QueueRow(
                  key: ValueKey('mobile_${item.id}'),
                  item: item,
                  index: index,
                  isCurrent: index == current,
                  startsAt: starts[index],
                  playerCubit: widget.playerCubit,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _QueueRow extends StatelessWidget {
  final MediaItem item;
  final int index;
  final bool isCurrent;
  final DateTime? startsAt;
  final StreamBeatsPlayerCubit playerCubit;
  const _QueueRow({
    super.key,
    required this.item,
    required this.index,
    required this.isCurrent,
    required this.startsAt,
    required this.playerCubit,
  });

  @override
  Widget build(BuildContext context) {
    final player = playerCubit.streambeatsPlayer;
    final art = item.artUri?.toString() ?? '';
    final meta = [item.artist ?? '', _length(item.duration)]
        .where((e) => e.isNotEmpty)
        .join(' · ');
    return ReorderableDelayedDragStartListener(
      index: index,
      child: Dismissible(
        key: ValueKey('dismiss_${item.id}'),
        direction: DismissDirection.startToEnd,
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 24),
          color: Colors.red.withValues(alpha: 0.8),
          child: const Icon(CupertinoIcons.delete, color: Colors.white),
        ),
        onDismissed: (_) => player.removeQueueItemAt(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Material(
            color: const Color(0xFF7C5CFF)
                .withValues(alpha: isCurrent ? 0.24 : 0),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => player.skipToQueueItem(index),
              child: SizedBox(
                height: 84,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox.square(
                          dimension: 62,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              LoadImageCached(
                                  imageUrl: art,
                                  fallbackUrl: art,
                                  fit: BoxFit.cover),
                              if (isCurrent)
                                const ColoredBox(
                                  color: Colors.black45,
                                  child: Icon(CupertinoIcons.waveform,
                                      color: Colors.white, size: 30),
                                ),
                            ],
                          ),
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
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 3),
                            Text(meta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white60, fontSize: 14.5)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      ValueListenableBuilder<bool>(
                        valueListenable: _editQueue,
                        builder: (context, edit, _) => edit
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: () =>
                                        player.removeQueueItemAt(index),
                                    icon: const Icon(
                                        CupertinoIcons.minus_circle_fill,
                                        color: Colors.redAccent),
                                  ),
                                  ReorderableDragStartListener(
                                    index: index,
                                    child: const Icon(CupertinoIcons.line_horizontal_3,
                                        color: Colors.white60),
                                  ),
                                ],
                              )
                            : Text(
                                isCurrent
                                    ? 'Sekarang'
                                    : startsAt == null
                                        ? ''
                                        : _clock(startsAt!),
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 14.5)),
                      ),
                    ],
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

class _QueueItem extends StatelessWidget {
  final MediaItem mediaItem;
  final int index;
  final StreamBeatsPlayerCubit playerCubit;
  final bool isDesktop;

  const _QueueItem({
    super.key,
    required this.mediaItem,
    required this.index,
    required this.playerCubit,
    required this.isDesktop,
  });

  @override
  Widget build(BuildContext context) {
    final songModel = mediaItemToTrack(mediaItem);

    Widget content = Dismissible(
      key: ValueKey('dismiss_${mediaItem.id}'),
      direction: DismissDirection.startToEnd,
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        color: Colors.red.withValues(alpha: 0.8),
        child: const Icon(CupertinoIcons.delete, color: Colors.white),
      ),
      onDismissed: (_) => playerCubit.streambeatsPlayer.removeQueueItemAt(index),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: EdgeInsets.only(right: isDesktop ? 8.0 : 0.0),
          child: Row(
            children: [
              Expanded(
                child: SongCardWidget(
                  showOptions: false,
                  onTap: () => playerCubit.streambeatsPlayer.skipToQueueItem(index),
                  song: songModel,
                  trailing: IconButton(
                    tooltip: 'More options',
                    iconSize: 20,
                    splashRadius: 18,
                    padding: const EdgeInsets.all(6),
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    color: Default_Theme.primaryColor2.withValues(alpha: 0.65),
                    icon: const Icon(CupertinoIcons.ellipsis),
                    onPressed: () => showMoreBottomSheet(
                      context,
                      songModel,
                      showAddToQueue: false,
                      showPlayNext: false,
                      showSinglePlay: true,
                    ),
                  ),
                ),
              ),
              if (isDesktop)
                ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    child: Icon(CupertinoIcons.line_horizontal_3,
                        color:
                            Default_Theme.primaryColor2.withValues(alpha: 0.4),
                        size: 20),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return isDesktop
        ? content
        : ReorderableDelayedDragStartListener(index: index, child: content);
  }
}