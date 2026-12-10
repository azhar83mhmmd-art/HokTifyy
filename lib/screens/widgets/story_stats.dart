import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:streambeats/services/streambeats_player.dart';

class Item {
  Item(this.name, this.sub, this.art);
  final String name, sub;
  String art;
  int sec = 0, plays = 0;
}

class Summary {
  int sec = 0, plays = 0, nightSec = 0;
  List<Item> songs = [], artists = [];
  String? genre, busiestDay;
}

/// Catatan dengar lokal per lagu per hari (disimpan 400 hari).
class StoryStats {
  static Timer? _timer;
  static String? _id;
  static int _acc = 0;
  static bool _busy = false;

  static Future<File> _file() async => File(
      '${(await getApplicationDocumentsDirectory()).path}/story_stats.json');

  static Future<List<dynamic>> _load() async {
    final f = await _file();
    if (!await f.exists()) return [];
    try {
      return jsonDecode(await f.readAsString()) as List;
    } catch (_) {
      await f.rename('${f.path}.rusak'); // jangan timpa riwayat lama
      return [];
    }
  }

  static void attach(StreamBeatsMusicPlayer player) {
    _timer ??= Timer.periodic(const Duration(seconds: 5), (_) async {
      final m = player.mediaItem.valueOrNull;
      if (_busy || m == null || !player.engine.playing) return;
      _busy = true;
      try {
        if (m.id != _id) {
          _id = m.id;
          _acc = 0;
        }
        _acc += 5;
        final now = DateTime.now();
        final day = now.toIso8601String().substring(0, 10);
        final old = now.subtract(const Duration(days: 400)).toIso8601String();
        final rows = await _load()
          ..removeWhere((r) => (r['d'] as String).compareTo(old) < 0);
        var i = rows.indexWhere(
            (r) => r['d'] == day && r['t'] == m.title && r['a'] == (m.artist ?? ''));
        if (i < 0) {
          rows.add({'d': day, 't': m.title, 'a': m.artist ?? '', 's': 0});
          i = rows.length - 1;
        }
        final r = rows[i];
        r['s'] += 5;
        r['al'] = m.album ?? '';
        r['art'] = m.artUri?.toString() ?? '';
        r['g'] = m.genre ?? '';
        if (now.hour >= 22 || now.hour < 4) r['n'] = (r['n'] ?? 0) + 5;
        // Satu putaran dihitung setelah 30 detik benar-benar diputar.
        if (_acc == 30) r['p'] = (r['p'] ?? 0) + 1;
        final len = m.duration?.inSeconds ?? 0;
        if (len >= 30 && _acc >= len) _acc = 0;
        final f = await _file();
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsString(jsonEncode(rows), flush: true);
        await tmp.rename(f.path);
      } finally {
        _busy = false;
      }
    });
  }

  static Future<Summary> summary(int days) async {
    final min = DateTime.now()
        .subtract(Duration(days: days - 1))
        .toIso8601String()
        .substring(0, 10);
    final out = Summary();
    final songs = <String, Item>{}, artists = <String, Item>{};
    final genres = <String, int>{}, perDay = <String, int>{};
    for (final r in await _load()) {
      if ((r['d'] as String).compareTo(min) < 0) continue;
      final s = r['s'] as int, p = (r['p'] ?? 0) as int;
      final a = (r['a'] as String).isEmpty ? 'Artis tidak dikenal' : r['a'] as String;
      final art = (r['art'] ?? '') as String;
      out.sec += s;
      out.plays += p;
      out.nightSec += (r['n'] ?? 0) as int;
      for (final e in [
        songs.putIfAbsent('${r['t']}|$a', () => Item(r['t'], a, art)),
        artists.putIfAbsent(a, () => Item(a, '', art)),
      ]) {
        e.sec += s;
        e.plays += p;
        if (art.isNotEmpty) e.art = art;
      }
      final g = (r['g'] ?? '') as String;
      if (g.isNotEmpty) genres.update(g, (v) => v + s, ifAbsent: () => s);
      perDay.update(r['d'], (v) => v + s, ifAbsent: () => s);
    }
    String? top(Map<String, int> m) => m.isEmpty
        ? null
        : m.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    out.songs = songs.values.toList()..sort((a, b) => b.sec - a.sec);
    out.artists = artists.values.toList()..sort((a, b) => b.sec - a.sec);
    out.genre = top(genres);
    out.busiestDay = top(perDay);
    return out;
  }

  static Future<(int, List<String>, String)> recap(int days) async {
    final s = await summary(days);
    return (
      s.sec ~/ 60,
      s.songs.take(5).map((e) => e.name).toList(),
      s.artists.isEmpty ? '-' : s.artists.first.name
    );
  }
}
