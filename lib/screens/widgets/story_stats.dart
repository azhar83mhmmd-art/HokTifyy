import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:streambeats/services/streambeats_player.dart';

/// Rekap dengar lokal: menit per lagu per hari (disimpan 31 hari).
class StoryStats {
  static Timer? _timer;

  static Future<File> _file() async => File(
      '${(await getApplicationDocumentsDirectory()).path}/story_stats.json');

  static Future<List<dynamic>> _load() async {
    try {
      return jsonDecode(await (await _file()).readAsString()) as List;
    } catch (_) {
      return [];
    }
  }

  static void attach(StreamBeatsMusicPlayer player) {
    _timer ??= Timer.periodic(const Duration(seconds: 10), (_) async {
      final m = player.mediaItem.valueOrNull;
      if (m == null || !player.engine.playing) return;
      final now = DateTime.now();
      final day = now.toIso8601String().substring(0, 10);
      final min = now.subtract(const Duration(days: 31)).toIso8601String();
      final rows = await _load()
        ..removeWhere((r) => (r['d'] as String).compareTo(min) < 0);
      final i = rows.indexWhere((r) => r['d'] == day && r['t'] == m.title);
      if (i < 0) {
        rows.add({'d': day, 't': m.title, 'a': m.artist ?? '', 's': 10});
      } else {
        rows[i]['s'] += 10;
      }
      await (await _file()).writeAsString(jsonEncode(rows));
    });
  }

  /// (menit, 5 lagu teratas, artis teratas) selama [days] hari terakhir.
  static Future<(int, List<String>, String)> recap(int days) async {
    final min = DateTime.now()
        .subtract(Duration(days: days - 1))
        .toIso8601String()
        .substring(0, 10);
    var total = 0;
    final songs = <String, int>{}, artists = <String, int>{};
    for (final r in await _load()) {
      if ((r['d'] as String).compareTo(min) < 0) continue;
      final s = r['s'] as int;
      total += s;
      songs.update(r['t'], (v) => v + s, ifAbsent: () => s);
      artists.update(r['a'], (v) => v + s, ifAbsent: () => s);
    }
    List<String> top(Map<String, int> m) =>
        (m.keys.toList()..sort((a, b) => m[b]!.compareTo(m[a]!))).take(5).toList();
    final a = top(artists);
    return (total ~/ 60, top(songs), a.isEmpty ? '-' : a.first);
  }
}
