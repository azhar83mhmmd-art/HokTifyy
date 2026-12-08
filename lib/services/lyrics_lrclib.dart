import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:streambeats/core/models/lyrics_models.dart';

/// Lirik langsung dari LrcLib (salah satu sumber lirik Metrolist).
Future<Lyrics?> fetchLrcLib({
  required String mediaId,
  required String title,
  required String artist,
  int? seconds,
}) async {
  final clean = title
      .replaceAll(
          RegExp(r'[\(\[][^\)\]]*(official|video|audio|lyric)[^\)\]]*[\)\]]',
              caseSensitive: false),
          '')
      .trim();
  final res = await http.get(Uri.https('lrclib.net', '/api/search', {
    'track_name': clean,
    'artist_name': artist,
  })).timeout(const Duration(seconds: 5));
  if (res.statusCode != 200) return null;

  Map<String, dynamic>? best;
  var bestScore = 1 << 30;
  for (final e in jsonDecode(utf8.decode(res.bodyBytes)) as List) {
    final m = e as Map<String, dynamic>;
    if (m['plainLyrics'] == null && m['syncedLyrics'] == null) continue;
    final diff = seconds == null
        ? 0
        : (((m['duration'] as num?)?.round() ?? 0) - seconds).abs();
    if (diff > 8) continue; // versi lain: waktunya tidak akan pas
    final score = diff + (m['syncedLyrics'] == null ? 100 : 0);
    if (score < bestScore) {
      best = m;
      bestScore = score;
    }
  }
  if (best == null) return null;

  final synced = best['syncedLyrics'] as String?;
  final duration = '${seconds ?? (best['duration'] as num?)?.round() ?? 0}';
  return Lyrics(
    id: '${best['id']}',
    title: title,
    artist: artist,
    lyricsPlain: (best['plainLyrics'] as String?) ??
        (synced ?? '').replaceAll(RegExp(r'\[[\d:.]+\] ?'), ''),
    lyricsSynced: synced,
    parsedLyrics: synced == null
        ? null
        : ParsedLyrics(syncedLyrics: synced, duration: duration),
    provider: LyricsProvider.plugin,
    duration: duration,
    mediaID: mediaId,
  );
}
