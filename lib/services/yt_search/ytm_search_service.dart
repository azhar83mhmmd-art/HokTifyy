import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:http/http.dart' as http;
import 'package:streambeats/src/rust/api/plugin/commands.dart'
    show ContentSearchFilter;
import 'package:streambeats/src/rust/api/plugin/models.dart';

/// Mesin pencarian native untuk YouTube Music.
///
/// Ini port Dart dari logika pencarian Metrolist
/// (`YouTubeSearchOperations`, `YouTubeSearchParser`, `YouTubeItemParser`):
///   * request langsung ke InnerTube klien WEB_REMIX (tanpa plugin / tanpa
///     jembatan Rust), satu koneksi HTTP yang dipakai ulang (keep-alive);
///   * filter pencarian memakai nilai `params` yang sama dengan Metrolist;
///   * hasil "Semua" dibaca dari kartu Hasil Teratas + rak (shelf);
///   * paging memakai continuation token;
///   * saran pencarian (teks + entitas) dari endpoint get_search_suggestions.
///
/// Hasil dikembalikan dalam model yang sama dengan plugin
/// ([PagedMediaItems]) sehingga layar pencarian tidak perlu diubah.
class YtmSearchService {
  YtmSearchService._();
  static final YtmSearchService instance = YtmSearchService._();

  /// Awalan penanda token halaman berikutnya milik mesin native, supaya
  /// "muat lebih banyak" tahu harus memanggil mesin mana.
  static const String tokenPrefix = 'ytm:';

  static const String _host = 'music.youtube.com';
  // Kunci web publik YouTube Music (sama dengan yang dipakai klien web).
  static const String _apiKey = 'AIzaSyC9XL3ZjWddXya6X74dJoCTL-WEYFDNX30';
  static const String _clientVersion = '1.20250310.01.00';
  static const Duration _timeout = Duration(seconds: 9);

  final http.Client _client = http.Client();

  // Nilai `params` filter, disalin dari SearchFilter di Metrolist.
  static const String _pSong = 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D';
  static const String _pAlbum = 'EgWKAQIYAWoKEAkQChAFEAMQBA%3D%3D';
  static const String _pArtist = 'EgWKAQIgAWoKEAkQChAFEAMQBA%3D%3D';
  static const String _pPlaylist = 'EgeKAQQoADgBagwQDhAKEAMQBRAJEAQ%3D';

  static String? _paramsFor(ContentSearchFilter f) => switch (f) {
        ContentSearchFilter.all => null,
        ContentSearchFilter.track => _pSong,
        ContentSearchFilter.album => _pAlbum,
        ContentSearchFilter.artist => _pArtist,
        ContentSearchFilter.playlist => _pPlaylist,
      };

  Map<String, dynamic> get _context => {
        'client': {
          'clientName': 'WEB_REMIX',
          'clientVersion': _clientVersion,
          // Bahasa Inggris agar label tipe ("Song", "Album", ...) stabil
          // dibaca parser; wilayah Indonesia agar katalog relevan.
          'hl': 'en',
          'gl': 'ID',
        },
        'user': {'lockedSafetyMode': false},
      };

  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> body, {
    Map<String, String>? query,
  }) async {
    final uri = Uri.https(_host, '/youtubei/v1/$endpoint', {
      'prettyPrint': 'false',
      'key': _apiKey,
      ...?query,
    });
    final res = await _client
        .post(
          uri,
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Origin': 'https://music.youtube.com',
            'Referer': 'https://music.youtube.com/',
            'X-Origin': 'https://music.youtube.com',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) '
                    'Gecko/20100101 Firefox/128.0',
          },
          body: jsonEncode({'context': _context, ...body}),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw http.ClientException('Search failed with HTTP ${res.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected search response');
    }
    return decoded;
  }

  // -------------------------------------------------------------------------
  // Pencarian
  // -------------------------------------------------------------------------

  /// Cari lagu/album/artis/playlist. [pluginId] dipakai untuk menandai ID
  /// (`pluginId::idLokal`) sama seperti yang dilakukan jembatan plugin.
  // Cache halaman pertama (5 menit) agar kata kunci / tab yang diulang instan.
  final Map<String, (DateTime, PagedMediaItems)> _cache = {};

  /// Antrean rekomendasi (radio) seperti Metrolist: endpoint `next`.
  Future<List<Track>> radio({
    required String pluginId,
    required String videoId,
  }) async {
    final response = await _post('next', {
      'videoId': videoId,
      'playlistId': 'RDAMVM$videoId',
      'isAudioOnly': true,
    });
    final stamp = _Stamper(pluginId);
    final items = _list(_g(response, [
      'contents', 'singleColumnMusicWatchNextResultsRenderer', 'tabbedRenderer',
      'watchNextTabbedResultsRenderer', 'tabs', 0, 'tabRenderer', 'content',
      'musicQueueRenderer', 'content', 'playlistPanelRenderer', 'contents',
    ]));
    final tracks = <Track>[];
    for (final raw in items) {
      final r = _g(raw, ['playlistPanelVideoRenderer']) ??
          _g(raw, ['playlistPanelVideoWrapperRenderer', 'primaryRenderer',
              'playlistPanelVideoRenderer']);
      if (r is! Map) continue;
      final id = _s(r, ['videoId']);
      final title = _runsText(_g(r, ['title', 'runs']));
      if (id == null || id == videoId || title.isEmpty) continue;
      final meta = _meta(_list(_g(r, ['longBylineText', 'runs'])), stamp);
      tracks.add(Track(
        id: stamp(id),
        title: title,
        artists: meta.artists,
        album: meta.album,
        durationMs: _durationMs(_runsText(_g(r, ['lengthText', 'runs']))),
        thumbnail: _artwork(
            _g(r, ['thumbnail', 'thumbnails']), ImageLayout.square),
        url: 'https://music.youtube.com/watch?v=$id',
        isExplicit: _hasExplicit(r['badges']),
      ));
    }
    return tracks;
  }

  Future<PagedMediaItems> search({
    required String pluginId,
    required String query,
    required ContentSearchFilter filter,
    String? pageToken,
  }) async {
    final stamp = _Stamper(pluginId);

    // Halaman lanjutan (continuation).
    if (pageToken != null && pageToken.startsWith(tokenPrefix)) {
      final token = pageToken.substring(tokenPrefix.length);
      final response = await _post(
        'search',
        const {},
        query: {'ctoken': token, 'continuation': token, 'type': 'next'},
      );
      return _parseFiltered(response, stamp, filter);
    }

    final key = '$pluginId|${filter.name}|${query.trim().toLowerCase()}';
    final hit = _cache[key];
    if (hit != null &&
        DateTime.now().difference(hit.$1) < const Duration(minutes: 5)) {
      return hit.$2;
    }

    final params = _paramsFor(filter);
    final response = await _post('search', {
      'query': query,
      if (params != null) 'params': params,
    });

    final result = params == null
        ? PagedMediaItems(items: _parseSummary(response, stamp))
        : _parseFiltered(response, stamp, filter);
    if (result.items.isNotEmpty) {
      if (_cache.length >= 40) _cache.remove(_cache.keys.first);
      _cache[key] = (DateTime.now(), result);
    }
    return result;
  }

  // -------------------------------------------------------------------------
  // Saran pencarian
  // -------------------------------------------------------------------------

  Future<(List<String>, List<EntitySuggestion>)> suggestions(
      String query) async {
    final response = await _post('music/get_search_suggestions', {
      'input': query,
    });
    final contents = _list(response['contents']);

    final queries = <String>[];
    for (final c in _list(_g(contents.isNotEmpty ? contents[0] : null, [
      'searchSuggestionsSectionRenderer',
      'contents',
    ]))) {
      final runs = _g(c, ['searchSuggestionRenderer', 'suggestion', 'runs']);
      final text = _runsText(runs);
      if (text.isNotEmpty) queries.add(text);
    }

    final stamp = _Stamper('');
    final entities = <EntitySuggestion>[];
    if (contents.length > 1) {
      for (final c in _list(
          _g(contents[1], ['searchSuggestionsSectionRenderer', 'contents']))) {
        final item = _parseItem(c, stamp);
        final e = item == null ? null : _toEntity(item);
        if (e != null) entities.add(e);
        if (entities.length >= 4) break;
      }
    }
    return (queries, entities);
  }

  EntitySuggestion? _toEntity(MediaItem item) {
    switch (item) {
      case MediaItem_Track(:final field0):
        return EntitySuggestion(
          id: field0.id,
          title: field0.title,
          subtitle: field0.artists.map((a) => a.name).join(', '),
          kind: EntityType.track,
          thumbnail: SuggestionArtwork(
              url: field0.thumbnail.url, urlLow: field0.thumbnail.urlLow),
        );
      case MediaItem_Album(:final field0):
        return EntitySuggestion(
          id: field0.id,
          title: field0.title,
          subtitle: field0.subtitle,
          kind: EntityType.album,
          thumbnail: field0.thumbnail == null
              ? null
              : SuggestionArtwork(
                  url: field0.thumbnail!.url, urlLow: field0.thumbnail!.urlLow),
        );
      case MediaItem_Artist(:final field0):
        return EntitySuggestion(
          id: field0.id,
          title: field0.name,
          subtitle: field0.subtitle,
          kind: EntityType.artist,
          thumbnail: field0.thumbnail == null
              ? null
              : SuggestionArtwork(
                  url: field0.thumbnail!.url, urlLow: field0.thumbnail!.urlLow),
        );
      case MediaItem_Playlist(:final field0):
        return EntitySuggestion(
          id: field0.id,
          title: field0.title,
          subtitle: field0.owner,
          kind: EntityType.playlist,
          thumbnail: SuggestionArtwork(
              url: field0.thumbnail.url, urlLow: field0.thumbnail.urlLow),
        );
    }
  }

  // -------------------------------------------------------------------------
  // Parser hasil (port dari YouTubeSearchParser)
  // -------------------------------------------------------------------------

  List<dynamic> _sectionContents(Map<String, dynamic> response) {
    final tabbed = _list(_g(response, [
      'contents',
      'tabbedSearchResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]));
    if (tabbed.isNotEmpty) return tabbed;
    return _list(
        _g(response, ['contents', 'sectionListRenderer', 'contents']));
  }

  /// Pencarian "Semua": kartu Hasil Teratas + rak Lagu/Video/Album/Artis/...
  List<MediaItem> _parseSummary(
      Map<String, dynamic> response, _Stamper stamp) {
    final top = <MediaItem>[];
    final shelves = <(String, List<MediaItem>)>[];

    for (final section in _sectionContents(response)) {
      final card = _g(section, ['musicCardShelfRenderer']);
      if (card is Map) {
        final cardItem = _parseCardShelf(card, stamp);
        if (cardItem != null) top.add(cardItem);
        for (final c in _list(card['contents'])) {
          final it = _parseItem(c, stamp);
          if (it != null) top.add(it);
        }
        continue;
      }
      final shelf = _g(section, ['musicShelfRenderer']);
      if (shelf is Map) {
        final title = _runsText(_g(shelf, ['title', 'runs']));
        final lower = title.toLowerCase();
        // Profil/podcast/episode tidak punya padanan di model aplikasi.
        if (lower.contains('profile') ||
            lower.contains('podcast') ||
            lower.contains('episode')) {
          continue;
        }
        final items = <MediaItem>[];
        for (final c in _list(shelf['contents'])) {
          final it = _parseItem(c, stamp);
          if (it != null) items.add(it);
        }
        if (items.isNotEmpty) shelves.add((title, items));
      }
    }

    int rank(String title) {
      final t = title.toLowerCase();
      if (t.startsWith('song')) return 0;
      if (t.startsWith('video')) return 1;
      if (t.startsWith('album') || t.startsWith('single')) return 2;
      if (t.startsWith('artist')) return 3;
      return 4; // playlist (featured/community) dan lainnya
    }

    final ordered = [...shelves]..sort((a, b) {
        final r = rank(a.$1).compareTo(rank(b.$1));
        return r != 0 ? r : shelves.indexOf(a).compareTo(shelves.indexOf(b));
      });

    final seen = <String>{};
    final out = <MediaItem>[];
    void add(MediaItem m) {
      if (seen.add(_idOf(m))) out.add(m);
    }

    top.forEach(add);
    for (final s in ordered) {
      s.$2.forEach(add);
    }
    return out;
  }

  /// Pencarian dengan filter + halaman lanjutan
  /// (port dari `searchFilteredOnCaller`).
  PagedMediaItems _parseFiltered(
    Map<String, dynamic> response,
    _Stamper stamp,
    ContentSearchFilter filter,
  ) {
    final raw = <dynamic>[];
    String? next;

    // Format lanjutan lama.
    final cont = _g(response, ['continuationContents', 'musicShelfContinuation']);
    if (cont is Map) {
      raw.addAll(_list(cont['contents']));
      next = _s(cont, ['continuations', 0, 'nextContinuationData', 'continuation']);
    }

    // Format lanjutan baru.
    final actions = _list(response['onResponseReceivedActions']);
    for (final a in actions) {
      final items = _list(_g(a, ['appendContinuationItemsAction', 'continuationItems']));
      for (final it in items) {
        final token = _s(it, [
          'continuationItemRenderer',
          'continuationEndpoint',
          'continuationCommand',
          'token'
        ]);
        if (token != null) {
          next ??= token;
        } else {
          raw.add(it);
        }
      }
    }

    // Halaman pertama.
    for (final section in _sectionContents(response)) {
      final shelf = _g(section, ['musicShelfRenderer']) ??
          _g(section, ['musicPlaylistShelfRenderer']);
      if (shelf is Map) {
        raw.addAll(_list(shelf['contents']));
        next ??= _s(shelf,
            ['continuations', 0, 'nextContinuationData', 'continuation']);
      }
      final nested = _list(_g(section, ['itemSectionRenderer', 'contents']));
      for (final n in nested) {
        final s = _g(n, ['musicShelfRenderer']);
        if (s is Map) raw.addAll(_list(s['contents']));
      }
    }

    final seen = <String>{};
    final items = <MediaItem>[];
    for (final r in raw) {
      final it = _parseItem(r, stamp);
      if (it == null) continue;
      // Pastikan hasil sesuai filter yang dipilih.
      final ok = switch (filter) {
        ContentSearchFilter.all => true,
        ContentSearchFilter.track => it is MediaItem_Track,
        ContentSearchFilter.album => it is MediaItem_Album,
        ContentSearchFilter.artist => it is MediaItem_Artist,
        ContentSearchFilter.playlist => it is MediaItem_Playlist,
      };
      if (ok && seen.add(_idOf(it))) items.add(it);
    }

    return PagedMediaItems(
      items: items,
      nextPageToken: next == null ? null : '$tokenPrefix$next',
    );
  }

  String _idOf(MediaItem m) => switch (m) {
        MediaItem_Track(:final field0) => 't:${field0.id}',
        MediaItem_Album(:final field0) => 'a:${field0.id}',
        MediaItem_Artist(:final field0) => 'r:${field0.id}',
        MediaItem_Playlist(:final field0) => 'p:${field0.id}',
      };

  // -------------------------------------------------------------------------
  // Parser item (port ringkas dari YouTubeItemParser)
  // -------------------------------------------------------------------------

  MediaItem? _parseCardShelf(Map card, _Stamper stamp) {
    final nav = card['onTap'] ??
        _g(card, ['title', 'runs', 0, 'navigationEndpoint']);
    final fake = <String, dynamic>{
      'title': card['title'],
      'navigationEndpoint': nav,
      'thumbnail': card['thumbnail'],
      'subtitle': card['subtitle'],
      'badges': card['subtitleBadges'] ?? card['badges'],
    };
    return _parseTwoRowLike(fake, stamp, isCard: true);
  }

  MediaItem? _parseItem(dynamic raw, _Stamper stamp) {
    try {
      if (raw is! Map) return null;
      final r = raw['musicResponsiveListItemRenderer'] ??
          raw['musicTwoRowItemRenderer'] ??
          raw;
      if (r is! Map) return null;
      if (r['flexColumns'] != null) return _parseResponsive(r, stamp);
      if (r['title'] != null) return _parseTwoRowLike(r, stamp);
      return null;
    } catch (e) {
      log('parseItem gagal: $e', name: 'YtmSearch');
      return null;
    }
  }

  MediaItem? _parseResponsive(Map r, _Stamper stamp) {
    final cols = _list(r['flexColumns']);
    if (cols.isEmpty) return null;
    final titleRuns = _g(cols[0],
        ['musicResponsiveListItemFlexColumnRenderer', 'text', 'runs']);
    final title = _runsText(titleRuns);
    if (title.isEmpty) return null;

    final subRuns = cols.length > 1
        ? _list(_g(cols[1],
            ['musicResponsiveListItemFlexColumnRenderer', 'text', 'runs']))
        : const <dynamic>[];

    final videoId = _s(r, ['playlistItemData', 'videoId']) ??
        _s(r, [
          'overlay',
          'musicItemThumbnailOverlayRenderer',
          'content',
          'musicPlayButtonRenderer',
          'playNavigationEndpoint',
          'watchEndpoint',
          'videoId'
        ]) ??
        _s(titleRuns, [0, 'navigationEndpoint', 'watchEndpoint', 'videoId']);

    final thumbs = _g(r, ['thumbnail', 'musicThumbnailRenderer', 'thumbnail', 'thumbnails']);
    final explicit = _hasExplicit(r['badges']);
    final fixedDuration = _fixedColumnDuration(r);

    if (videoId != null) {
      final meta = _meta(subRuns, stamp);
      return MediaItem.track(Track(
        id: stamp(videoId),
        title: title,
        artists: meta.artists,
        album: meta.album,
        durationMs: _durationMs(meta.durationText ?? fixedDuration),
        thumbnail: _artwork(thumbs, ImageLayout.square),
        url: 'https://music.youtube.com/watch?v=$videoId',
        isExplicit: explicit,
      ));
    }

    final nav = r['navigationEndpoint'];
    return _browseItem(
      nav: nav,
      title: title,
      subRuns: subRuns,
      thumbs: thumbs,
      stamp: stamp,
    );
  }

  MediaItem? _parseTwoRowLike(Map r, _Stamper stamp, {bool isCard = false}) {
    final titleRuns = _g(r, ['title', 'runs']);
    final title = _runsText(titleRuns);
    if (title.isEmpty) return null;
    final subRuns = _list(_g(r, ['subtitle', 'runs']));
    final thumbs = _g(r, [
          'thumbnailRenderer',
          'musicThumbnailRenderer',
          'thumbnail',
          'thumbnails'
        ]) ??
        _g(r, ['thumbnail', 'musicThumbnailRenderer', 'thumbnail', 'thumbnails']);
    final nav = r['navigationEndpoint'] ?? _g(titleRuns, [0, 'navigationEndpoint']);

    final videoId = _s(nav, ['watchEndpoint', 'videoId']);
    if (videoId != null) {
      final meta = _meta(subRuns, stamp);
      return MediaItem.track(Track(
        id: stamp(videoId),
        title: title,
        artists: meta.artists,
        album: meta.album,
        durationMs: _durationMs(meta.durationText),
        thumbnail: _artwork(thumbs, ImageLayout.square),
        url: 'https://music.youtube.com/watch?v=$videoId',
        isExplicit: _hasExplicit(r['badges']),
      ));
    }
    return _browseItem(
      nav: nav,
      title: title,
      subRuns: subRuns,
      thumbs: thumbs,
      stamp: stamp,
    );
  }

  MediaItem? _browseItem({
    required dynamic nav,
    required String title,
    required List<dynamic> subRuns,
    required dynamic thumbs,
    required _Stamper stamp,
  }) {
    final browseId = _s(nav, ['browseEndpoint', 'browseId']);
    if (browseId == null) return null;
    final pageType = _pageType(nav);
    final meta = _meta(subRuns, stamp);

    if (_isArtistType(pageType) || browseId.startsWith('UC')) {
      return MediaItem.artist(ArtistSummary(
        id: stamp(browseId),
        name: title,
        thumbnail: _artwork(thumbs, ImageLayout.circular),
        subtitle: meta.tail,
        url: 'https://music.youtube.com/channel/$browseId',
      ));
    }
    if (pageType == 'MUSIC_PAGE_TYPE_ALBUM' ||
        pageType == 'MUSIC_PAGE_TYPE_AUDIOBOOK' ||
        browseId.startsWith('MPRE')) {
      return MediaItem.album(AlbumSummary(
        id: stamp(browseId),
        title: title,
        artists: meta.artists,
        thumbnail: _artwork(thumbs, ImageLayout.square),
        subtitle: meta.tail,
        year: meta.year,
        url: 'https://music.youtube.com/browse/$browseId',
      ));
    }
    if (pageType == 'MUSIC_PAGE_TYPE_PLAYLIST' || browseId.startsWith('VL')) {
      final playlistId =
          browseId.startsWith('VL') ? browseId.substring(2) : browseId;
      return MediaItem.playlist(PlaylistSummary(
        id: stamp(playlistId),
        title: title,
        owner: meta.artists.isNotEmpty ? meta.artists.first.name : meta.tail,
        thumbnail: _artwork(thumbs, ImageLayout.square),
        url: 'https://music.youtube.com/playlist?list=$playlistId',
      ));
    }
    // Podcast, profil, genre, dsb. tidak dipetakan.
    return null;
  }

  static bool _isArtistType(String? t) =>
      t == 'MUSIC_PAGE_TYPE_ARTIST' ||
      t == 'MUSIC_PAGE_TYPE_USER_CHANNEL' ||
      t == 'MUSIC_PAGE_TYPE_LIBRARY_ARTIST';

  static String? _pageType(dynamic nav) => _s(nav, [
        'browseEndpoint',
        'browseEndpointContextSupportedConfigs',
        'browseEndpointContextMusicConfig',
        'pageType'
      ]);

  // ---- Metadata dari baris subjudul ("Artis • Album • 3:45") --------------

  static final RegExp _durationRe = RegExp(r'^\d{1,2}(:\d{2}){1,2}$');
  static final RegExp _yearRe = RegExp(r'^\d{4}$');
  static const Set<String> _typeLabels = {
    'song', 'video', 'single', 'ep', 'album', 'artist', 'playlist',
    'podcast', 'episode', 'profile', 'station',
  };

  _Meta _meta(List<dynamic> runs, _Stamper stamp) {
    final artists = <ArtistSummary>[];
    AlbumSummary? album;
    String? durationText;
    int? year;
    final loose = <String>[];

    for (final run in runs) {
      final text = _s(run, ['text'])?.trim() ?? '';
      if (text.isEmpty || text == '•' || text == '&' || text == ',') continue;
      final nav = _g(run, ['navigationEndpoint']);
      final browseId = _s(nav, ['browseEndpoint', 'browseId']);
      final type = _pageType(nav);

      if (browseId != null && _isArtistType(type)) {
        artists.add(ArtistSummary(id: stamp(browseId), name: text));
      } else if (browseId != null &&
          (type == 'MUSIC_PAGE_TYPE_ALBUM' || browseId.startsWith('MPRE'))) {
        album = AlbumSummary(id: stamp(browseId), title: text, artists: const []);
      } else if (_durationRe.hasMatch(text)) {
        durationText = text;
      } else if (_yearRe.hasMatch(text)) {
        year = int.tryParse(text);
      } else if (!_typeLabels.contains(text.toLowerCase())) {
        loose.add(text);
      }
    }

    // Artis tanpa tautan (mis. video): ambil teks pertama yang bukan angka
    // statistik (views/subscribers/...).
    if (artists.isEmpty) {
      for (final t in loose) {
        final l = t.toLowerCase();
        if (l.contains('view') ||
            l.contains('subscriber') ||
            l.contains('play') ||
            l.contains('song') ||
            l.contains('listener')) {
          continue;
        }
        artists.add(ArtistSummary(id: 'name:$t', name: t));
        break;
      }
    }

    final tail = loose.isEmpty ? null : loose.join(' • ');
    return _Meta(
      artists: artists,
      album: album,
      durationText: durationText,
      year: year,
      tail: tail,
    );
  }

  static String? _fixedColumnDuration(Map r) {
    final t = _s(r, [
      'fixedColumns',
      0,
      'musicResponsiveListItemFixedColumnRenderer',
      'text',
      'runs',
      0,
      'text'
    ]);
    return t != null && _durationRe.hasMatch(t.trim()) ? t.trim() : null;
  }

  static BigInt? _durationMs(String? text) {
    if (text == null) return null;
    final parts = text.split(':').map(int.tryParse).toList();
    if (parts.any((p) => p == null) || parts.isEmpty) return null;
    var seconds = 0;
    for (final p in parts) {
      seconds = seconds * 60 + p!;
    }
    return BigInt.from(seconds * 1000);
  }

  static bool _hasExplicit(dynamic badges) {
    for (final b in _list(badges)) {
      if (_s(b, ['musicInlineBadgeRenderer', 'icon', 'iconType']) ==
          'MUSIC_EXPLICIT_BADGE') {
        return true;
      }
    }
    return false;
  }

  // ---- Gambar --------------------------------------------------------------

  static final RegExp _wh = RegExp(r'=w\d+-h\d+[^&]*$');
  static final RegExp _sz = RegExp(r'=s\d+[^&]*$');

  static String _resize(String url, int size) {
    if (_wh.hasMatch(url)) return url.replaceFirst(_wh, '=w$size-h$size-l90-rj');
    if (_sz.hasMatch(url)) return url.replaceFirst(_sz, '=s$size');
    return url;
  }

  static Artwork _artwork(dynamic thumbs, ImageLayout layout) {
    final list = _list(thumbs);
    final last = list.isEmpty ? null : _s(list.last, ['url']);
    final base = last ?? '';
    return Artwork(
      url: _resize(base, 544),
      urlLow: _resize(base, 226),
      urlHigh: _resize(base, 1200),
      layout: layout,
    );
  }
}

// ===========================================================================
// Util
// ===========================================================================

class _Stamper {
  final String pluginId;
  const _Stamper(this.pluginId);
  String call(String id) {
    if (pluginId.isEmpty || id.contains('::')) return id;
    return '$pluginId::$id';
  }
}

class _Meta {
  final List<ArtistSummary> artists;
  final AlbumSummary? album;
  final String? durationText;
  final int? year;
  final String? tail;
  const _Meta({
    required this.artists,
    this.album,
    this.durationText,
    this.year,
    this.tail,
  });
}

dynamic _g(dynamic o, List<Object> path) {
  var cur = o;
  for (final k in path) {
    if (cur is Map && k is String) {
      cur = cur[k];
    } else if (cur is List && k is int) {
      cur = (k >= 0 && k < cur.length) ? cur[k] : null;
    } else {
      return null;
    }
  }
  return cur;
}

String? _s(dynamic o, List<Object> path) {
  final v = _g(o, path);
  return v is String ? v : null;
}

List<dynamic> _list(dynamic o) => o is List ? o : const <dynamic>[];

String _runsText(dynamic runs) {
  final b = StringBuffer();
  for (final r in _list(runs)) {
    final t = _s(r, ['text']);
    if (t != null) b.write(t);
  }
  return b.toString();
}
