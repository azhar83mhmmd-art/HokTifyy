import 'package:streambeats/screens/widgets/saved_albums_filmstrip.dart';
import 'dart:ui';

import 'package:streambeats/blocs/media_player/streambeats_player_cubit.dart';
import 'package:streambeats/plugins/blocs/import/content_import_cubit.dart';
import 'package:streambeats/plugins/blocs/import/content_import_state.dart';
import 'package:streambeats/core/models/media_playlist_model.dart';
import 'package:streambeats/screens/screen/library_views/more_opts_sheet.dart';
import 'package:streambeats/screens/screen/common_views/album_view.dart';
import 'package:streambeats/screens/screen/common_views/artist_view.dart';
import 'package:streambeats/screens/screen/common_views/playlist_view.dart';
import 'package:streambeats/screens/widgets/more_bottom_sheet.dart';
import 'package:streambeats/screens/widgets/join_shared_playlist_bottomsheet.dart';
import 'package:streambeats/screens/widgets/sign_board_widget.dart';
import 'package:streambeats/screens/widgets/song_tile.dart';
import 'dart:async';
import 'package:streambeats/plugins/utils/media_id.dart';
import 'package:flutter/material.dart';
import 'package:streambeats/screens/widgets/library_collections.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:streambeats/services/supabase_playlist_service.dart';
import 'package:streambeats/screens/widgets/snackbar.dart';
import 'package:streambeats/blocs/library/cubit/library_items_cubit.dart';
import 'package:streambeats/core/constants/route_paths.dart';
import 'package:streambeats/screens/widgets/create_playlist_bottomsheet.dart';
import 'package:streambeats/screens/widgets/libitem_tile.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/l10n/app_localizations.dart';
import 'package:iconsx_plus/iconsx_plus.dart';
import 'package:streambeats/blocs/library/search_cubit/library_search_cubit.dart';
import 'package:streambeats/core/models/library_search_result.dart';
import 'package:streambeats/screens/widgets/animated_list_item.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => LibrarySearchCubit(
        searchTracks: context.read<LibraryItemsCubit>().searchTracks,
      ),
      child: const _LibraryScreenView(),
    );
  }
}

class _LibraryScreenView extends StatefulWidget {
  const _LibraryScreenView();

  @override
  State<_LibraryScreenView> createState() => _LibraryScreenViewState();
}

class _LibraryScreenViewState extends State<_LibraryScreenView> {
  final ValueNotifier<String> _searchQuery = ValueNotifier('');
  bool _isSearching = false;
  bool _isReordering = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<Map<String, String>> _sharedPlaylists = [];
  StreamSubscription<void>? _refreshSub;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadSharedPlaylists();
    _refreshSub = SupabasePlaylistService.refreshStream.listen((_) {
      _loadSharedPlaylists();
    });
  }

  @override
  void dispose() {
    _refreshSub?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _searchQuery.dispose();
    super.dispose();
  }

  Future<void> _loadSharedPlaylists() async {
    final list = await SupabasePlaylistService.getLocalSharedPlaylists();
    if (mounted) {
      setState(() {
        _sharedPlaylists = list;
      });
    }
  }

  void _showSharedPlaylistOpts(BuildContext context, String code, String title) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xE61B1C21),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Text('Kode: $code', style: const TextStyle(color: Colors.white70)),
            ),
            const Divider(color: Colors.white10),
            ListTile(
              leading: const Icon(Icons.copy_rounded, color: Colors.white),
              title: const Text('Salin Kode Playlist', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                Clipboard.setData(ClipboardData(text: code));
                SnackbarService.showMessage('Kode playlist berhasil disalin!');
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
              title: const Text('Hapus dari Daftar', style: TextStyle(color: Colors.redAccent)),
              onTap: () async {
                Navigator.pop(context);
                await SupabasePlaylistService.removeLocalSharedPlaylist(code);
                SnackbarService.showMessage('Playlist dihapus dari daftar.');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    _searchQuery.value = query;

    final itemsState = context.read<LibraryItemsCubit>().state;
    context.read<LibrarySearchCubit>().search(query, itemsState);
  }

  void _openSearch() {
    setState(() {
      _isSearching = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.requestFocus();
    });
  }

  void _closeSearch() {
    _searchController.clear();
    _searchQuery.value = '';
    context.read<LibrarySearchCubit>().clearSearch();
    setState(() {
      _isSearching = false;
    });
  }

  void _dismissKeyboard() {
    _searchFocusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<LibraryItemsCubit, LibraryItemsState>(
          builder: (context, itemsState) {
            if (itemsState is LibraryItemsLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (itemsState is LibraryItemsError) {
              return Center(
                child: SignBoardWidget(
                  message: itemsState.message,
                  icon: Icons.error_outline_rounded,
                ),
              );
            }

            final hasLocalPlaylists = itemsState.playlists.isNotEmpty;
            final hasSharedPlaylists = _sharedPlaylists.isNotEmpty;

            if (!hasLocalPlaylists && !hasSharedPlaylists) {
              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  customDiscoverBar(context),
                  const SliverToBoxAdapter(child: LibraryCollections()),
                  SliverFillRemaining(
                    child: Center(
                      child: SignBoardWidget(
                        message:
                            AppLocalizations.of(context)!.libraryEmptyState,
                        icon: MingCute.playlist_fill,
                      ),
                    ),
                  ),
                
SliverToBoxAdapter(
    child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24)),
],
              );
            }

            return BlocBuilder<LibrarySearchCubit, LibrarySearchState>(
              builder: (context, searchState) {
                final isSearching = searchState is LibrarySearchSuccess;
                final isLoading = searchState is LibrarySearchLoading;

                final filteredPlaylists = isSearching
                    ? searchState.filteredPlaylists
                    : itemsState.playlists;
                final filteredSongs = isSearching
                    ? searchState.songResults
                    : <SongSearchResult>[];

                final hasResults =
                    filteredPlaylists.isNotEmpty || filteredSongs.isNotEmpty;

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    customDiscoverBar(context),
                    if (_isSearching)
                      SliverToBoxAdapter(
                        child: _buildSearchBar(),
                      ),
                    if (!isSearching && !_isReordering)
                      const SliverToBoxAdapter(child: LibraryCollections()),
                    if (!isSearching && !_isReordering)
                      SliverToBoxAdapter(
                        child: SavedAlbumsFilmstrip(storageKeys: [
                          for (final p in filteredPlaylists)
                            if (p.type == PlaylistType.album) p.storageKey
                        ]),
                      ),
                    if (isLoading)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          child: Center(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Default_Theme.accentColor1
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_isSearching && !hasResults && !isLoading)
                      SliverFillRemaining(
                        child: Center(
                          child: SignBoardWidget(
                            message:
                                AppLocalizations.of(context)!.emptyNoResults,
                            icon: MingCute.search_line,
                          ),
                        ),
                      ),
                    if (hasResults) ...[
                      if (filteredSongs.isNotEmpty)
                        _buildSongSearchResults(context, filteredSongs),
                      if (filteredPlaylists.isNotEmpty) ...[
                        if (_isReordering && !isSearching)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.035),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Default_Theme.accentColor2
                                        .withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: Default_Theme.accentColor2
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        Icons.drag_indicator_rounded,
                                        color: Default_Theme.accentColor2
                                            .withValues(alpha: 0.95),
                                        size: 16,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        AppLocalizations.of(context)!
                                            .importReorderTip,
                                        style: Default_Theme.secondoryTextStyle
                                            .merge(TextStyle(
                                          color: Default_Theme.primaryColor2
                                              .withValues(alpha: 0.72),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        )),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          setState(() => _isReordering = false),
                                      style: TextButton.styleFrom(
                                        foregroundColor:
                                            Default_Theme.accentColor2,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        AppLocalizations.of(context)!
                                            .importDone,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        _ListOfPlaylists(
                          playlists: filteredPlaylists,
                          isReorderable: _isReordering && !isSearching,
                          onEnterReorder: isSearching
                              ? null
                              : () => setState(() => _isReordering = true),
                        ),
                      ],
                    ],
                    if (_sharedPlaylists.isNotEmpty && !isSearching) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                          child: Text(
                            'Playlist Bersama',
                            style: Default_Theme.secondoryTextStyle.merge(
                              const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverList.builder(
                        itemCount: _sharedPlaylists.length,
                        itemBuilder: (context, index) {
                          final sp = _sharedPlaylists[index];
                          final code = sp['code'] ?? '';
                          final title = sp['title'] ?? 'Playlist Bersama';
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF8C96A3), Color(0xFF047857)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.group_rounded, color: Colors.white, size: 22),
                            ),
                            title: Text(
                              title,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              'Kode: $code',
                              style: const TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.more_vert_rounded, color: Colors.white54),
                              onPressed: () => _showSharedPlaylistOpts(context, code, title),
                            ),
                            onTap: () {
                              context.pushNamed(
                                'SharedPlaylist',
                                queryParameters: {'code': code, 'title': title},
                              );
                            },
                          );
                        },
                      ),
                    ],
                  
SliverToBoxAdapter(
    child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 24)),
],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          color: Default_Theme.primaryColor1.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextField(
          controller: _searchController,
          focusNode: _searchFocusNode,
          autofocus: false,
          textInputAction: TextInputAction.search,
          style: Default_Theme.secondoryTextStyle.merge(
            const TextStyle(
              color: Default_Theme.primaryColor1,
              fontSize: 15,
            ),
          ),
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context)!.searchHintLibrary,
            hintStyle: Default_Theme.secondoryTextStyle.merge(
              TextStyle(
                color: Default_Theme.primaryColor1.withValues(alpha: 0.4),
                fontSize: 15,
              ),
            ),
            prefixIcon: Icon(
              MingCute.search_line,
              color: Default_Theme.primaryColor1.withValues(alpha: 0.5),
              size: 20,
            ),
            suffixIcon: ValueListenableBuilder<String>(
              valueListenable: _searchQuery,
              builder: (context, query, _) {
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: query.isEmpty
                      ? const SizedBox.shrink(key: ValueKey('empty'))
                      : IconButton(
                          key: const ValueKey('clear'),
                          icon: Icon(
                            MingCute.close_fill,
                            color: Default_Theme.primaryColor1
                                .withValues(alpha: 0.5),
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                          },
                        ),
                );
              },
            ),
            border: InputBorder.none,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildSongSearchResults(
      BuildContext context, List<SongSearchResult> songs) {
    return SliverList.builder(
      itemCount: songs.length,
      itemBuilder: (context, index) {
        final result = songs[index];
        return AnimatedListItem(
          key: ValueKey('song_${result.song.id}_${result.playlistName}'),
          index: index,
          child: Padding(
            padding: const EdgeInsets.only(left: 4, right: 0),
            child: SongCardWidget(
              song: result.song,
              showOptions: true,
              subtitleOverride:
                  AppLocalizations.of(context)!.libraryIn(result.playlistName),
              onTap: () async {
                _dismissKeyboard();
                final playlist = await context
                    .read<LibraryItemsCubit>()
                    .getPlaylistByName(result.playlistName);
                if (playlist != null && context.mounted) {
                  final songIdx =
                      playlist.tracks.indexWhere((s) => s.id == result.song.id);
                  context.read<StreamBeatsPlayerCubit>().streambeatsPlayer.loadPlaylist(
                        playlist,
                        idx: songIdx >= 0 ? songIdx : 0,
                        doPlay: true,
                      );
                }
              },
              onOptionsTap: () {
                showMoreBottomSheet(context, result.song);
              },
            ),
          ),
        );
      },
    );
  }

  /// Tombol aksi header berukuran kompak supaya semua ikon (cari, buat,
  /// gabung, import) selalu muat di layar sempit dan tidak terpotong.
  Widget _headerAction({
    required IconData icon,
    required VoidCallback onPressed,
    String? tooltip,
    Color? color,
    double size = 22,
  }) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.06),
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, size: size, color: color ?? Default_Theme.primaryColor1),
    );
  }

  void _openImport(BuildContext context) {
    final importPhase = context.read<ContentImportCubit>().state.phase;
    final isOngoing = importPhase != ImportPhase.idle &&
        importPhase != ImportPhase.done &&
        importPhase != ImportPhase.error;
    if (isOngoing) {
      final pluginId = context.read<ContentImportCubit>().state.pluginId ?? '';
      context.pushNamed(RoutePaths.importProcess,
          queryParameters: {'pluginId': pluginId});
    } else {
      context.pushNamed(RoutePaths.importMediaFromPlatforms);
    }
  }

  SliverAppBar customDiscoverBar(BuildContext context) {
    return SliverAppBar(
      floating: true,
      pinned: false,
      automaticallyImplyLeading: false,
      titleSpacing: 16,
      surfaceTintColor: const Color(0xD9121316),
      backgroundColor: Colors.transparent,
      flexibleSpace: const GlassBar(),
      title: Row(
        children: [
          // Judul boleh mengecil agar tombol di kanan tidak pernah terdorong keluar.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                AppLocalizations.of(context)!.libraryTitle,
                maxLines: 1,
                style: Default_Theme.primaryTextStyle.merge(
                  const TextStyle(
                    fontSize: 30,
                    color: Default_Theme.primaryColor1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _headerAction(
            icon: _isSearching ? MingCute.close_fill : MingCute.search_line,
            color: _isSearching ? Default_Theme.accentColor2 : null,
            onPressed: () => _isSearching ? _closeSearch() : _openSearch(),
          ),
          const SizedBox(width: 6),
          _headerAction(
            icon: MingCute.add_fill,
            size: 23,
            tooltip: 'Buat Playlist',
            onPressed: () => createPlaylistDialog(context),
          ),
          const SizedBox(width: 6),
          _headerAction(
            icon: MingCute.user_add_fill,
            size: 21,
            tooltip: 'Gabung Playlist Bersama',
            onPressed: () => joinSharedPlaylistDialog(context),
          ),
          const SizedBox(width: 6),
          _headerAction(
            icon: FontAwesome.file_import_solid,
            size: 19,
            tooltip: 'Import Playlist',
            onPressed: () => _openImport(context),
          ),
        ],
      ),
    );
  }
}

class _ListOfPlaylists extends StatelessWidget {
  final List<PlaylistItemProperties> playlists;
  final bool isReorderable;
  final VoidCallback? onEnterReorder;
  const _ListOfPlaylists({
    required this.playlists,
    this.isReorderable = false,
    this.onEnterReorder,
  });

  static LibItemTypes _toCardType(PlaylistType type) {
    switch (type) {
      case PlaylistType.artist:
        return LibItemTypes.artist;
      case PlaylistType.album:
        return LibItemTypes.album;
      case PlaylistType.remotePlaylist:
        return LibItemTypes.onlPlaylist;
      case PlaylistType.userPlaylist:
        return LibItemTypes.userPlaylist;
    }
  }

  static Future<void> _openLibraryItem(
      BuildContext context, PlaylistItemProperties item) async {
    if (item.type == PlaylistType.userPlaylist) {
      context.pushNamed(
        RoutePaths.playlistView,
        extra: item.storageKey,
      );
      return;
    }

    final playlist = await context
        .read<LibraryItemsCubit>()
        .resolveLibraryItem(item.storageKey);
    if (!context.mounted || playlist == null) return;

    switch (playlist.type) {
      case PlaylistType.artist:
        if (playlist.artists == null || playlist.artists!.isEmpty) return;
        final artist = playlist.artists!.first;
        final pluginId = pluginIdOf(artist.id);
        if (pluginId == null || pluginId.isEmpty) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ArtistView(artist: artist, pluginId: pluginId),
          ),
        );
        return;
      case PlaylistType.album:
        if (playlist.album == null) return;
        final album = playlist.album!;
        final pluginId = pluginIdOf(album.id);
        if (pluginId == null || pluginId.isEmpty) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AlbumView(album: album, pluginId: pluginId),
          ),
        );
        return;
      case PlaylistType.remotePlaylist:
        if (playlist.remotePlaylist == null) return;
        final remote = playlist.remotePlaylist!;
        final pluginId = pluginIdOf(remote.id);
        if (pluginId == null || pluginId.isEmpty) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                OnlPlaylistView(playlist: remote, pluginId: pluginId),
          ),
        );
        return;
      case PlaylistType.userPlaylist:
        return;
    }
  }

  Widget _buildTile(BuildContext context, PlaylistItemProperties playlist) {
    void openMenu() {
      showPlaylistOptsExtSheet(
        context,
        playlist.playlistName,
        playlistId: playlist.playlistId,
        isPinned: playlist.isPinned,
      );
    }

    return LibItemCard(
      onTap: isReorderable ? null : () => _openLibraryItem(context, playlist),
      onSecondaryTap: isReorderable ? null : openMenu,
      onLongPress: isReorderable
          ? null
          : () => onEnterReorder != null ? onEnterReorder!() : openMenu,
      onMenuTap: isReorderable ? null : openMenu,
      showMenuButton: !isReorderable,
      title: playlist.playlistName,
      coverArt: playlist.coverImgUrl ?? '',
      subtitle: playlist.subTitle ?? '',
      type: _toCardType(playlist.type),
      isPinned: playlist.isPinned,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!isReorderable) {
      return SliverList.builder(
        itemCount: playlists.length,
        itemBuilder: (context, index) {
          return AnimatedListItem(
            index: index,
            child: _buildTile(context, playlists[index]),
          );
        },
      );
    }

    return SliverReorderableList(
      itemBuilder: (context, index) {
        return KeyedSubtree(
          key: ValueKey(playlists[index].playlistId),
          child: Stack(
            children: [
              IgnorePointer(
                ignoring: true,
                child: _buildTile(context, playlists[index]),
              ),
              Positioned(
                right: 14,
                top: 0,
                bottom: 0,
                child: Center(
                  child: ReorderableDragStartListener(
                    index: index,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color:
                            Default_Theme.accentColor2.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Default_Theme.accentColor2
                              .withValues(alpha: 0.20),
                        ),
                      ),
                      child: Icon(
                        Icons.drag_handle_rounded,
                        color:
                            Default_Theme.accentColor2.withValues(alpha: 0.90),
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      itemExtent: 80,
      itemCount: playlists.length,
      proxyDecorator: _proxyDecorator,
      onReorder: (oldIndex, newIndex) {
        context.read<LibraryItemsCubit>().reorderLibrary(oldIndex, newIndex);
      },
    );
  }
}

Widget _proxyDecorator(Widget child, int index, Animation<double> animation) {
  return AnimatedBuilder(
    animation: animation,
    builder: (BuildContext context, Widget? child) {
      final double animValue = Curves.easeInOut.transform(animation.value);
      final double elevation = lerpDouble(0, 6, animValue)!;
      return Material(
        elevation: elevation,
        color: Default_Theme.surfaceHighColor,
        borderRadius: BorderRadius.circular(12),
        shadowColor: Default_Theme.accentColor2.withValues(alpha: 0.25),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Default_Theme.accentColor2.withValues(alpha: 0.20),
            ),
          ),
          child: child,
        ),
      );
    },
    child: child,
  );
}