import 'package:streambeats/core/constants/route_paths.dart';
import 'dart:developer';
import 'package:streambeats/blocs/explore/cubit/explore_cubits.dart';
import 'package:streambeats/blocs/internet_connectivity/cubit/connectivity_cubit.dart';
import 'package:streambeats/blocs/lastdotfm/lastdotfm_cubit.dart';
import 'package:streambeats/blocs/media_player/streambeats_player_cubit.dart';
import 'package:streambeats/blocs/mini_player/mini_player_cubit.dart';
import 'package:streambeats/blocs/notification/notification_cubit.dart';
import 'package:streambeats/blocs/settings_cubit/cubit/settings_cubit.dart';
import 'package:streambeats/core/di/service_locator.dart';
import 'package:streambeats/core/models/exported.dart';
import 'package:streambeats/core/models/media_playlist_model.dart';
import 'package:streambeats/plugins/blocs/content/content_bloc.dart';
import 'package:streambeats/plugins/blocs/content/content_event.dart';
import 'package:streambeats/plugins/blocs/content/content_state.dart';
import 'package:streambeats/plugins/blocs/plugin/plugin_bloc.dart';
import 'package:streambeats/plugins/blocs/plugin/plugin_state.dart';
import 'package:streambeats/screens/screen/home_views/recents_view.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/about.dart';
import 'package:streambeats/screens/widgets/more_bottom_sheet.dart';
import 'package:streambeats/screens/widgets/sign_board_widget.dart';
import 'package:streambeats/screens/widgets/song_tile.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:streambeats/screens/screen/home_views/notification_view.dart';
import 'package:streambeats/screens/screen/home_views/setting_view.dart';
import 'package:streambeats/screens/screen/home_views/timer_view.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:iconsx_plus/iconsx_plus.dart';
import 'chart/carousal_widget.dart';
import '../widgets/horizontal_card_view.dart';
import '../widgets/hok_mix_card.dart';
import '../widgets/tab_list_widget.dart';
import 'package:streambeats/screens/widgets/global_footer.dart';
import 'package:streambeats/screens/widgets/stats/user_avatar.dart';
import 'package:streambeats/services/stats/stats_models.dart';
import 'package:streambeats/services/stats/stats_repository.dart';
import 'package:streambeats/services/supabase_auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:streambeats/services/update_service.dart';
import 'package:streambeats/screens/widgets/search_result_widgets.dart';
import 'package:streambeats/screens/widgets/glass_home_widgets.dart';
import 'package:streambeats/utils/pallete_generator.dart';
import 'package:badges/badges.dart' as badges;

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  bool isUpdateChecked = false;
  late final ContentBloc _homeContentBloc;
  Future<List<Track>> lFMData = Future.value(const []);

  /// Posisi gulir vertikal (untuk judul kecil "Beranda" yang muncul saat digulir).
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0);

  /// Rona latar Beranda, diambil dari warna sampul lagu terakhir.
  Color _tone = Default_Theme.accentColor1;
  String? _toneUrl;

  @override
  void initState() {
    super.initState();
    _homeContentBloc = ContentBloc(pluginService: ServiceLocator.pluginService);
    _tryLoadHomeSections();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService.checkUpdate(context);
      if (mounted) _updateTone(context.read<RecentlyCubit>().state.tracks);
    });
  }

  void _tryLoadHomeSections() {
    final settingsState = context.read<SettingsCubit>().state;
    if (!settingsState.settingsReady) return;

    final pluginState = context.read<PluginBloc>().state;
    final contentResolvers = pluginState.loadedContentResolvers;
    if (contentResolvers.isEmpty) return;

    final preferredId = settingsState.homePluginId;
    if (preferredId.isNotEmpty) {
      final isAlreadyLoaded =
          contentResolvers.any((p) => p.manifest.id == preferredId);
      if (!isAlreadyLoaded) {
        final isInstalled = pluginState.availablePlugins
            .any((p) => p.manifest.id == preferredId);
        if (isInstalled) return; // Preferred plugin is loading — wait for it
      }
    }

    final pluginId = _effectiveHomePluginId(contentResolvers);

    if (_homeContentBloc.state.activePluginId == pluginId &&
        _homeContentBloc.state.homeSections != null) {
      return;
    }

    _homeContentBloc.add(GetHomeSections(pluginId: pluginId));
  }

  String _effectiveHomePluginId(List<dynamic> loadedResolvers) {
    final preferredId = context.read<SettingsCubit>().state.homePluginId;
    final hasPreferred = preferredId.isNotEmpty &&
        loadedResolvers.any((plugin) => plugin.manifest.id == preferredId);
    return hasPreferred ? preferredId : loadedResolvers.first.manifest.id;
  }

  @override
  void dispose() {
    _scrollOffset.dispose();
    _homeContentBloc.close();
    super.dispose();
  }

  Future<void> _updateTone(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    final url = tracks.first.thumbnail.urlLow ?? tracks.first.thumbnail.url;
    if (url == _toneUrl) return;
    _toneUrl = url;
    try {
      final palette = await getPalleteFromImage(url);
      final raw = palette.darkMutedColor?.color ??
          palette.dominantColor?.color ??
          palette.vibrantColor?.color;
      if (raw == null || !mounted) return;
      // Jaga agar rona tetap gelap & tidak terlalu jenuh (teks tetap terbaca).
      final hsl = HSLColor.fromColor(raw);
      final toned = hsl
          .withLightness(hsl.lightness.clamp(0.18, 0.40).toDouble())
          .withSaturation(hsl.saturation.clamp(0.0, 0.65).toDouble())
          .toColor();
      setState(() => _tone = toned);
    } catch (_) {
      // Tanpa rona khusus: pakai warna aksen bawaan.
    }
  }

  List<Track> _tracksOf(Section section) {
    final out = <Track>[];
    for (final item in section.items) {
      item.when(
        track: (t) => out.add(t),
        album: (_) {},
        artist: (_) {},
        playlist: (_) {},
      );
    }
    return out;
  }

  /// Bagian lagu pertama dari plugin dipakai sebagai "Pilihan untuk kamu".
  List<Track> _pickTracks(ContentState content) {
    final sections = content.homeSections ?? const <Section>[];
    for (final s in sections) {
      final tracks = _tracksOf(s);
      if (tracks.length >= 4) return tracks;
    }
    return const [];
  }

  List<Track> _shuffleTracks(RecentlyCubitState recent, ContentState content) {
    final seen = <String>{};
    final out = <Track>[];
    for (final t in [
      ...recent.frequentTracks,
      ...recent.tracks,
      ..._pickTracks(content),
    ]) {
      if (seen.add(t.id)) out.add(t);
    }
    return out;
  }

  Future<List<Track>> fetchLFMPicks(bool state, BuildContext ctx) async {
    if (state) {
      try {
        final data = await lFMData;
        if (data.isNotEmpty) return data;
        if (ctx.mounted) {
          final pluginState = ctx.read<PluginBloc>().state;
          final priority = ctx.read<SettingsCubit>().state.resolverPriority;
          final allIds = pluginState.loadedContentResolvers
              .map((p) => p.manifest.id)
              .toList();
          final resolverIds = [
            ...priority.where(allIds.contains),
            ...allIds.where((id) => !priority.contains(id)),
          ];
          lFMData = ctx.read<LastdotfmCubit>().getRecommendedTracks(
                resolverPluginIds: resolverIds,
              );
        }
        return (await lFMData);
      } catch (e) {
        log(e.toString(), name: "ExploreScreen");
      }
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    // Di mobile, padding bawah sudah mencakup tinggi MorphBar (extendBody).
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return MultiBlocListener(
      listeners: [
        BlocListener<SettingsCubit, SettingsState>(
          listenWhen: (previous, current) =>
              previous.homePluginId != current.homePluginId ||
              (!previous.settingsReady && current.settingsReady),
          listener: (context, state) {
            _homeContentBloc.add(const ClearHomeSections());
            _tryLoadHomeSections();
          },
        ),
        BlocListener<PluginBloc, PluginState>(
          listenWhen: (previous, current) {
            return previous.loadedContentResolvers !=
                    current.loadedContentResolvers ||
                previous.loadedPluginIds != current.loadedPluginIds;
          },
          listener: (context, state) {
            if (state.loadedContentResolvers.isEmpty) {
              _homeContentBloc.add(const ClearHomeSections());
              return;
            }

            final activePluginId = _homeContentBloc.state.activePluginId;
            if (activePluginId != null &&
                !state.loadedPluginIds.contains(activePluginId)) {
              _homeContentBloc.add(const ClearHomeSections());
              _tryLoadHomeSections();
              return;
            }

            _tryLoadHomeSections();
          },
        ),
        BlocListener<RecentlyCubit, RecentlyCubitState>(
          listenWhen: (a, b) =>
              (a.tracks.isEmpty ? null : a.tracks.first.id) !=
              (b.tracks.isEmpty ? null : b.tracks.first.id),
          listener: (context, state) => _updateTone(state.tracks),
        ),
      ],
      child: Scaffold(
        backgroundColor: Default_Theme.themeColor,
        body: Stack(
          children: [
            Positioned.fill(child: GlassHomeBackdrop(tone: _tone)),
            RefreshIndicator(
              edgeOffset: topInset,
              onRefresh: () async {
                final pluginId = _effectiveHomePluginId(
                  context.read<PluginBloc>().state.loadedContentResolvers,
                );
                _homeContentBloc.add(
                  GetHomeSections(pluginId: pluginId, bypassCache: true),
                );
              },
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
                    _scrollOffset.value = n.metrics.pixels;
                  }
                  return false; // jangan konsumsi: MorphBar ikut mendengarkan
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: topInset + 4)),
                    SliverToBoxAdapter(
                      child: GlassGreetingHeader(
                        actions: [
                          const TimerIcon(),
                          const SizedBox(width: 8),
                          const NotificationIcon(),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Menu',
                            onPressed: () => GlobalFooter
                                .scaffoldKey.currentState
                                ?.openDrawer(),
                            icon: const Icon(Icons.menu_rounded,
                                color: Colors.white),
                          ),
                          const SizedBox(width: 2),
                          const _HomeAvatar(),
                        ],
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: BlocBuilder<RecentlyCubit, RecentlyCubitState>(
                        builder: (context, recent) =>
                            BlocBuilder<ContentBloc, ContentState>(
                          bloc: _homeContentBloc,
                          builder: (context, content) =>
                              _buildGlassHome(context, recent, content),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(child: SizedBox(height: bottomInset + 110)),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: GlassPinnedTitle(scrollOffset: _scrollOffset),
            ),
            Positioned(
              right: 16,
              bottom: bottomInset + 14,
              child: BlocBuilder<RecentlyCubit, RecentlyCubitState>(
                builder: (context, recent) =>
                    BlocBuilder<ContentBloc, ContentState>(
                  bloc: _homeContentBloc,
                  builder: (context, content) => GlassShuffleFab(
                    tracks: _shuffleTracks(recent, content),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassHome(
    BuildContext context,
    RecentlyCubitState recent,
    ContentState content,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final sections = content.homeSections ?? const <Section>[];
    final history = recent.tracks;

    // Bagian lagu dari plugin: pertama -> "Pilihan untuk kamu", kedua ->
    // carousel "Mirip dengan ...". Sisanya tetap tampil lewat kartu lama.
    final trackSections = <Section>[
      for (final s in sections)
        if (_tracksOf(s).length >= 4) s,
    ];
    final pickSection = trackSections.isNotEmpty ? trackSections[0] : null;
    final similarSection = trackSections.length > 1 ? trackSections[1] : null;
    final remaining = <Section>[
      for (final s in sections)
        if (s.id != pickSection?.id && s.id != similarSection?.id) s,
    ];

    final pickTracks =
        pickSection == null ? const <Track>[] : _tracksOf(pickSection);
    final List<Track> quick = recent.frequentTracks.length >= 4
        ? recent.frequentTracks
        : (history.length >= 4 ? history : pickTracks);
    final pickList = (identical(quick, pickTracks) && pickTracks.length > 9)
        ? pickTracks.skip(6).toList()
        : pickTracks;

    final pluginId = content.activePluginId ??
        context.read<SettingsCubit>().state.homePluginId;
    final favorites = buildFavoriteItems(
      context,
      tracks: recent.frequentTracks,
      artists: recent.frequentArtists,
      pluginId: pluginId,
    );

    final similarTracks =
        similarSection == null ? const <Track>[] : _tracksOf(similarSection);
    final similarMatch = similarSection == null
        ? null
        : RegExp(r'^(?:similar to|mirip dengan)\s+(.+)$', caseSensitive: false)
            .firstMatch(similarSection.title.trim());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassQuickPicks(tracks: quick),
        GlassStreakCard(days: recent.streakDays),
        const SizedBox(height: 16),
        const GlassMoodChips(),
        if (history.isNotEmpty) ...[
          GlassSectionTitle(
            title: 'Lanjutkan',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const HistoryView()),
            ),
          ),
          BlocSelector<MiniPlayerCubit, MiniPlayerState, String?>(
            selector: (s) => s.track?.id,
            builder: (context, currentId) => GlassCardCarousel(
              currentTrackId: currentId,
              items: [
                for (final t in history.take(12))
                  glassItemFromTrack(context, t, history, 'Lanjutkan'),
              ],
            ),
          ),
        ],
        BlocBuilder<SettingsCubit, SettingsState>(
          builder: (context, state) {
            if (!state.lFMPicks) return const SizedBox.shrink();
            return FutureBuilder<List<Track>>(
              future: fetchLFMPicks(state.lFMPicks, context),
              builder: (context, snapshot) {
                final picks = snapshot.data;
                if (picks == null || picks.isEmpty) {
                  return const SizedBox.shrink();
                }
                return GlassPickList(
                  title: l10n.exploreLastFmPicks,
                  tracks: picks,
                );
              },
            );
          },
        ),
        if (pickList.isNotEmpty)
          GlassPickList(title: 'Pilihan untuk kamu', tracks: pickList),
        if (favorites.length >= 3)
          GlassFavoritesGrid(title: 'Andalan kamu', items: favorites),
        if (similarSection != null && similarTracks.isNotEmpty) ...[
          if (similarMatch != null)
            GlassSimilarHeader(
              label: 'Mirip dengan',
              title: similarMatch.group(1)!,
              imageUrl: similarTracks.first.thumbnail.urlLow ??
                  similarTracks.first.thumbnail.url,
            )
          else
            GlassSectionTitle(title: similarSection.title),
          BlocSelector<MiniPlayerCubit, MiniPlayerState, String?>(
            selector: (s) => s.track?.id,
            builder: (context, currentId) => GlassCardCarousel(
              cardWidth: 162,
              currentTrackId: currentId,
              items: [
                for (final t in similarTracks.take(14))
                  glassItemFromTrack(
                      context, t, similarTracks, similarSection.title),
              ],
            ),
          ),
        ],
        // Fitur lama tetap ada: campuran harian & carousel chart.
        HokDailyMixCard(tracks: history),
        const CaraouselWidget(),
        if (remaining.isNotEmpty)
          _HomeSectionsList(
            sections: remaining,
            contentBloc: _homeContentBloc,
            state: content,
          ),
        _buildContentStatus(context, content),
      ],
    );
  }

  /// Keadaan plugin / jaringan (sama seperti sebelumnya), hanya tampil bila
  /// belum ada section sama sekali.
  Widget _buildContentStatus(BuildContext context, ContentState state) {
    final pluginState = context.read<PluginBloc>().state;
    if (pluginState.loadedContentResolvers.isEmpty) {
      return const SignBoardWidget(
        message:
            'No content plugin loaded.\nLoad a Content Resolver in Plugin Manager.',
        icon: MingCute.plugin_2_line,
      );
    }

    final hasSections = (state.homeSections ?? const []).isNotEmpty;
    if (hasSections) return const SizedBox.shrink();

    final activePluginId = state.activePluginId;
    if (activePluginId != null &&
        !pluginState.loadedPluginIds.contains(activePluginId)) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: SignBoardWidget(
          message:
              'Refreshing Discover source...\nThe previous source is no longer available.',
          icon: MingCute.warning_line,
        ),
      );
    }

    if (state.homeSectionsStatus == DetailStatus.loading) {
      return BlocBuilder<ConnectivityCubit, ConnectivityState>(
        builder: (context, connState) {
          if (connState == ConnectivityState.disconnected) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: SignBoardWidget(
                message: 'No Internet Connection!',
                icon: MingCute.wifi_off_line,
              ),
            );
          }
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(
                color: Default_Theme.accentColor2,
              ),
            ),
          );
        },
      );
    }

    if (state.homeSectionsStatus == DetailStatus.error) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: SignBoardWidget(
          message: state.error ?? 'Failed to load home sections.',
          icon: MingCute.sweats_line,
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Avatar di header Beranda -> membuka profil (logika sama seperti sebelumnya).
class _HomeAvatar extends StatelessWidget {
  const _HomeAvatar();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: SupabaseAuthService.authStateChanges,
      builder: (context, snapshot) {
        final user = SupabaseAuthService.currentUser;
        String initials = 'HT';
        if (user != null && !user.isAnonymous) {
          final meta = user.userMetadata ?? {};
          final name = (meta['full_name'] ?? user.email ?? 'U').toString();
          final parts =
              name.split(RegExp(r'[\s@._-]+')).where((e) => e.isNotEmpty);
          initials = parts.take(2).map((e) => e[0].toUpperCase()).join();
          if (initials.isEmpty) initials = 'U';
        }
        // Muat profil (nama/foto/frame) sekali bila sudah login.
        if (user != null) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => StatsRepository.instance.warmProfile());
        } else if (StatsRepository.instance.myProfile.value != null) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => StatsRepository.instance.clearProfile());
        }
        return GestureDetector(
          onTap: () => context.pushNamed(RoutePaths.profileScreen),
          child: ValueListenableBuilder<UserProfile?>(
            valueListenable: StatsRepository.instance.myProfile,
            builder: (context, prof, _) {
              if (prof != null && user != null) {
                return UserAvatar(
                  name: prof.displayName,
                  url: prof.avatarUrl,
                  accent: prof.accentColor,
                  frame: prof.frame,
                  size: 44,
                  borderColor: Colors.white.withValues(alpha: 0.18),
                  borderWidth: 1.5,
                );
              }
              return Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Default_Theme.primaryContainerColor,
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18), width: 1.5),
                ),
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Default_Theme.onPrimaryContainerColor,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _HomeSectionsList extends StatelessWidget {
  final List<Section> sections;
  final ContentBloc contentBloc;
  final ContentState state;

  const _HomeSectionsList({
    required this.sections,
    required this.contentBloc,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.only(top: 0),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sections.length,
      itemBuilder: (context, index) {
        final section = sections[index];
        return HorizontalCardView(
          section: section,
          pluginId: contentBloc.state.activePluginId ?? '',
          canLoadMore: section.moreLink != null,
          isLoadingMore: state.isHomeSectionLoading(section.id),
          onLoadMore: section.moreLink == null
              ? null
              : () {
                  contentBloc.add(
                    LoadMoreHomeSectionItems(
                      pluginId: contentBloc.state.activePluginId ?? '',
                      sectionId: section.id,
                      moreLink: section.moreLink!,
                    ),
                  );
                },
        );
      },
    );
  }
}

class CustomDiscoverBar extends StatelessWidget {
  const CustomDiscoverBar({super.key});

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Selamat Pagi';
    if (hour < 15) return 'Selamat Siang';
    if (hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      floating: false,
      snap: false,
      surfaceTintColor: Default_Theme.themeColor,
      backgroundColor: Default_Theme.themeColor,
      automaticallyImplyLeading: false,
      toolbarHeight: 76,
      bottom: const _HomeSearchBar(),
      titleSpacing: 20,
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getGreeting(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: Default_Theme.accentColor2,
                  ),
                ),
                const Text(
                  'Beranda',
                  style: TextStyle(
                    fontSize: 32,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const TimerIcon(),
          const NotificationIcon(),
          // Menu (drawer) dipindah ke tombol ini; avatar membuka profil.
          IconButton(
            tooltip: 'Menu',
            onPressed: () =>
                GlobalFooter.scaffoldKey.currentState?.openDrawer(),
            icon: const Icon(Icons.menu_rounded, color: Colors.white),
          ),
          const SizedBox(width: 2),
          // Avatar → Profil
          StreamBuilder<AuthState>(
            stream: SupabaseAuthService.authStateChanges,
            builder: (context, snapshot) {
              final user = SupabaseAuthService.currentUser;
              String initials = 'HT';
              if (user != null && !user.isAnonymous) {
                final meta = user.userMetadata ?? {};
                final name = (meta['full_name'] ?? user.email ?? 'U').toString();
                final parts =
                    name.split(RegExp(r'[\s@._-]+')).where((e) => e.isNotEmpty);
                initials = parts.take(2).map((e) => e[0].toUpperCase()).join();
                if (initials.isEmpty) initials = 'U';
              }
              // Muat profil (nama/foto/frame) sekali bila sudah login.
              if (user != null) {
                WidgetsBinding.instance.addPostFrameCallback(
                    (_) => StatsRepository.instance.warmProfile());
              } else if (StatsRepository.instance.myProfile.value != null) {
                WidgetsBinding.instance.addPostFrameCallback(
                    (_) => StatsRepository.instance.clearProfile());
              }
              return GestureDetector(
                onTap: () => context.pushNamed(RoutePaths.profileScreen),
                child: ValueListenableBuilder<UserProfile?>(
                  valueListenable: StatsRepository.instance.myProfile,
                  builder: (context, prof, _) {
                    if (prof != null && user != null) {
                      return UserAvatar(
                        name: prof.displayName,
                        url: prof.avatarUrl,
                        accent: prof.accentColor,
                        frame: prof.frame,
                        size: 44,
                        borderColor: Colors.white.withValues(alpha: 0.18),
                        borderWidth: 1.5,
                      );
                    }
                    return Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Default_Theme.primaryContainerColor,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                            width: 1.5),
                      ),
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Default_Theme.onPrimaryContainerColor,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Search bar widget shown below the app bar on the home screen.
class _HomeSearchBar extends StatelessWidget implements PreferredSizeWidget {
  const _HomeSearchBar();

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                context.go('/Search');
              },
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: Default_Theme.surfaceHighColor,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 14),
                    const Icon(
                      MingCute.search_2_line,
                      color: Default_Theme.primaryColor2,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      l10n.searchHintExplore,
                      style: Default_Theme.primaryTextStyle.merge(
                        const TextStyle(
                          fontSize: 14,
                          color: Default_Theme.primaryColor2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Filter icon
          Container(
            height: 52,
            width: 52,
            decoration: const BoxDecoration(
              color: Default_Theme.primaryContainerColor,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              MingCute.filter_line,
              color: Default_Theme.onPrimaryContainerColor,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationIcon extends StatelessWidget {
  const NotificationIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationCubit, NotificationState>(
      builder: (context, state) {
        if (state is NotificationInitial || state.notifications.isEmpty) {
          return IconButton(
            padding: const EdgeInsets.all(5),
            constraints: const BoxConstraints(),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const NotificationView(),
                ),
              );
            },
            icon: const Icon(
              MingCute.notification_line,
              color: Default_Theme.primaryColor1,
              size: 30.0,
            ),
          );
        }
        return badges.Badge(
          badgeContent: Padding(
            padding: const EdgeInsets.all(1.5),
            child: Text(
              state.notifications.length.toString(),
              style: Default_Theme.primaryTextStyle.merge(
                const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Default_Theme.primaryColor2,
                ),
              ),
            ),
          ),
          badgeStyle: const badges.BadgeStyle(
            badgeColor: Default_Theme.accentColor2,
            shape: badges.BadgeShape.circle,
          ),
          position: badges.BadgePosition.topEnd(top: -10, end: -5),
          child: IconButton(
            padding: const EdgeInsets.all(5),
            constraints: const BoxConstraints(),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const NotificationView(),
                ),
              );
            },
            icon: const Icon(
              MingCute.notification_line,
              color: Default_Theme.primaryColor1,
              size: 30.0,
            ),
          ),
        );
      },
    );
  }
}

class TimerIcon extends StatelessWidget {
  const TimerIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      padding: const EdgeInsets.all(5),
      constraints: const BoxConstraints(),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const TimerView()),
        );
      },
      icon: const Icon(
        MingCute.stopwatch_line,
        color: Default_Theme.primaryColor1,
        size: 30.0,
      ),
    );
  }
}

class SettingsIcon extends StatelessWidget {
  const SettingsIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      padding: const EdgeInsets.all(5),
      constraints: const BoxConstraints(),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const SettingsView()),
        );
      },
      icon: const Icon(
        MingCute.settings_3_line,
        color: Default_Theme.primaryColor1,
        size: 30.0,
      ),
    );
  }
}

class SiteIcon extends StatelessWidget {
  const SiteIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      padding: const EdgeInsets.all(5),
      constraints: const BoxConstraints(),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const About()),
        );
      },
      icon: const Icon(
        MingCute.flower_4_fill,
        color: Default_Theme.primaryColor1,
        size: 28.0,
      ),
    );
  }
}