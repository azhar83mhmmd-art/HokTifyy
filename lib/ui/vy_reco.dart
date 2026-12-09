import 'dart:async';
import 'dart:math';

/// Port logika rekomendasi Metrolist (HomeViewModel + SongDao) ke Dart.
/// Mesin ini mandiri: sambungkan lewat [VyRecoSource] ke database riwayat dan API pencarianmu.

class VySong {
  const VySong({required this.id, required this.title, required this.artist, this.artUrl});
  final String id;
  final String title;
  final String artist;
  final String? artUrl;
}

/// Satu kali dengar. [playTimeMs] = lama diputar (ms).
class VyPlayEvent {
  const VyPlayEvent({required this.songId, required this.timestampMs, required this.playTimeMs});
  final String songId;
  final int timestampMs;
  final int playTimeMs;
}

abstract class VyRecoSource {
  /// Seluruh riwayat dengar, urutan bebas.
  Future<List<VyPlayEvent>> events();

  /// Lagu terkait satu lagu (di Metrolist: related_song_map / endpoint "next").
  Future<List<VySong>> related(String songId);

  /// Lagu sedang tren (chart). Dipakai untuk pengguna baru tanpa riwayat.
  Future<List<VySong>> trending();

  /// Detail lagu dari id (untuk menampilkan hasil dari riwayat).
  Future<VySong?> song(String id);
}

class VyHomeReco {
  const VyHomeReco({
    this.quickPicks = const [],
    this.keepListening = const [],
    this.forgottenFavorites = const [],
    this.trending = const [],
    this.isColdStart = false,
  });
  final List<VySong> quickPicks;
  final List<VySong> keepListening;
  final List<VySong> forgottenFavorites;
  final List<VySong> trending;
  final bool isColdStart;
}

class VyReco {
  VyReco(this.src, {Random? random}) : _rnd = random ?? Random();
  final VyRecoSource src;
  final Random _rnd;
  static const _day = 86400000;

  /// [excludedIds]: lagu yang disembunyikan/diblokir pengguna.
  Future<VyHomeReco> build({Set<String> excludedIds = const {}, int? nowMs}) async {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final events = await src.events();
    final trending = _clean(await _safe(src.trending), excludedIds);

    // Pengguna baru: belum ada riwayat -> pakai tren, diacak (Metrolist: fallback ke apiQuickPicks).
    if (events.isEmpty) {
      final shuffled = [...trending]..shuffle(_rnd);
      return VyHomeReco(quickPicks: shuffled.take(20).toList(), trending: trending, isColdStart: true);
    }

    final seeds = _quickPickSeeds(events, now);
    final quick = await _quickPicks(seeds, excludedIds);
    final forgotten = await _resolve(_forgottenFavorites(events, now), excludedIds);
    final keep = await _resolve(_keepListening(events, now), excludedIds);

    // classicQuickPicks: quickPicks + 8 forgotten favorites, distinct, shuffle, take 20.
    final merged = <String, VySong>{};
    for (final s in [...quick, ...forgotten.take(8)]) {
      merged.putIfAbsent(s.id, () => s);
    }
    var picks = merged.values.toList()..shuffle(_rnd);
    picks = picks.take(20).toList();
    if (picks.isEmpty) picks = ([...trending]..shuffle(_rnd)).take(20).toList();

    return VyHomeReco(quickPicks: picks, keepListening: keep, forgottenFavorites: forgotten, trending: trending);
  }

  /// Acak ulang daftar untuk tampilan yang "berganti terus".
  List<VySong> rotate(List<VySong> source, {int count = 6}) {
    final l = [...source]..shuffle(_rnd);
    return l.take(count).toList();
  }

  // ---- SongDao.quickPicks: benih = 5 terakhir + 5 teratas 7 hari + 10 teratas sepanjang waktu ----
  List<String> _quickPickSeeds(List<VyPlayEvent> events, int now) {
    final byTime = [...events]..sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
    final last5 = byTime.take(5).map((e) => e.songId);

    final week = <String, int>{};
    for (final e in events.where((e) => e.timestampMs > now - 7 * _day)) {
      week[e.songId] = (week[e.songId] ?? 0) + e.playTimeMs;
    }
    final top5Week = (week.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(5).map((e) => e.key);

    final total = <String, int>{};
    for (final e in events) {
      total[e.songId] = (total[e.songId] ?? 0) + e.playTimeMs;
    }
    final top10All = (total.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(10).map((e) => e.key);

    return {...last5, ...top5Week, ...top10All}.toList();
  }

  // Lagu terkait dihitung berapa benih yang merujuknya (referredCount), urut menurun, maksimal 100.
  Future<List<VySong>> _quickPicks(List<String> seeds, Set<String> excluded) async {
    final counts = <String, int>{};
    final byId = <String, VySong>{};
    final lists = await Future.wait(seeds.map((id) => _safe(() => src.related(id))));
    for (final rel in lists) {
      final seen = <String>{};
      for (final s in rel) {
        if (!seen.add(s.id)) continue;
        counts[s.id] = (counts[s.id] ?? 0) + 1;
        byId.putIfAbsent(s.id, () => s);
      }
    }
    final ids = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return _clean(ids.take(100).map((i) => byId[i]!).toList(), excluded);
  }

  // ---- SongDao.forgottenFavorites: dulu sering, 30 hari terakhir jarang (0.2 * lama < baru) ----
  List<String> _forgottenFavorites(List<VyPlayEvent> events, int now) {
    final cut = now - 30 * _day;
    final oldT = <String, int>{};
    final newT = <String, int>{};
    final hasOld = <String>{};
    for (final e in events) {
      if (e.timestampMs < cut) {
        hasOld.add(e.songId);
        oldT[e.songId] = (oldT[e.songId] ?? 0) + e.playTimeMs;
      } else if (e.timestampMs > cut) {
        newT[e.songId] = (newT[e.songId] ?? 0) + e.playTimeMs;
      }
    }
    final ids = hasOld.where((id) => 0.2 * (oldT[id] ?? 0) > (newT[id] ?? 0)).toList()
      ..sort((a, b) => (oldT[a] ?? 0).compareTo(oldT[b] ?? 0)); // ORDER BY oldPlayTime
    return ids.take(100).toList();
  }

  // ---- mostPlayedSongs(30 hari, limit 20): "Lanjutkan mendengarkan" ----
  List<String> _keepListening(List<VyPlayEvent> events, int now) {
    final t = <String, int>{};
    for (final e in events.where((e) => e.timestampMs > now - 30 * _day && e.timestampMs <= now)) {
      t[e.songId] = (t[e.songId] ?? 0) + e.playTimeMs;
    }
    final ids = t.keys.toList()..sort((a, b) => t[b]!.compareTo(t[a]!));
    return ids.take(20).toList();
  }

  Future<List<VySong>> _resolve(List<String> ids, Set<String> excluded) async {
    final songs = await Future.wait(ids.map((i) => _safe(() => src.song(i))));
    return _clean(songs.whereType<VySong>().toList(), excluded);
  }

  List<VySong> _clean(List<VySong> l, Set<String> excluded) {
    final seen = <String>{};
    return l.where((s) => !excluded.contains(s.id) && seen.add(s.id)).toList();
  }

  Future<T> _safe<T>(FutureOr<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return (T == List<VySong>) ? (<VySong>[] as T) : (null as T);
    }
  }
}
