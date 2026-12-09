import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Jenis api berdasarkan panjang streak.
class FlameTier {
  const FlameTier({
    required this.name,
    required this.minDays,
    required this.colors,
    required this.blurb,
  });

  final String name;
  final int minDays;

  /// [luar, tengah, inti] dari gelap ke terang.
  final List<int> colors;
  final String blurb;
}

const List<FlameTier> kFlameTiers = [
  FlameTier(
    name: 'Bara',
    minDays: 0,
    colors: [0xFF5C5F6B, 0xFF8A8D99, 0xFFC3C5CE],
    blurb: 'Belum menyala. Dengarkan satu lagu untuk memulai.',
  ),
  FlameTier(
    name: 'Percikan',
    minDays: 1,
    colors: [0xFFFF8F1F, 0xFFFFB347, 0xFFFFE08A],
    blurb: 'Hari pertama. Percikan kecil yang mulai hidup.',
  ),
  FlameTier(
    name: 'Api Unggun',
    minDays: 3,
    colors: [0xFFFF6A00, 0xFFFF9A2E, 0xFFFFD36B],
    blurb: 'Tiga hari berturut-turut, apinya mulai stabil.',
  ),
  FlameTier(
    name: 'Obor',
    minDays: 7,
    colors: [0xFFE8341C, 0xFFFF6A1F, 0xFFFFC15A],
    blurb: 'Seminggu penuh. Api yang tidak mudah padam.',
  ),
  FlameTier(
    name: 'Api Biru',
    minDays: 14,
    colors: [0xFF1F5BFF, 0xFF3FA2FF, 0xFFBDE6FF],
    blurb: 'Dua minggu. Suhunya naik, warnanya berubah biru.',
  ),
  FlameTier(
    name: 'Api Hijau',
    minDays: 30,
    colors: [0xFF0E9F6E, 0xFF34D399, 0xFFC8FFE6],
    blurb: 'Sebulan konsisten. Api langka berwarna zamrud.',
  ),
  FlameTier(
    name: 'Api Ungu',
    minDays: 60,
    colors: [0xFF7A2BFF, 0xFFB26BFF, 0xFFEBD7FF],
    blurb: 'Dua bulan. Api mistis yang jarang dimiliki.',
  ),
  FlameTier(
    name: 'Api Emas',
    minDays: 100,
    colors: [0xFFD99A00, 0xFFFFC62E, 0xFFFFF3B0],
    blurb: 'Seratus hari. Api emas kebanggaan pendengar sejati.',
  ),
  FlameTier(
    name: 'Api Pelangi',
    minDays: 200,
    colors: [0xFFFF3D81, 0xFF7C5CFF, 0xFF3DDCFF],
    blurb: 'Tingkat tertinggi. Api berwarna spektrum penuh.',
  ),
];

FlameTier flameTierFor(int days) {
  var tier = kFlameTiers.first;
  for (final t in kFlameTiers) {
    if (days >= t.minDays) tier = t;
  }
  return tier;
}

/// Keadaan streak yang ditampilkan ke UI.
@immutable
class StreakState {
  const StreakState({
    required this.count,
    required this.best,
    required this.listenedToday,
    required this.recoveriesLeft,
    required this.atRisk,
    required this.todayKey,
  });

  final int count;
  final int best;
  final bool listenedToday;

  /// Sisa kuota pemulihan hari ini (maks [StreakService.maxRecoveries]).
  final int recoveriesLeft;

  /// True bila ada streak tapi hari ini belum mendengarkan.
  final bool atRisk;
  final String todayKey;

  FlameTier get tier => flameTierFor(count);

  static const empty = StreakState(
    count: 0,
    best: 0,
    listenedToday: false,
    recoveriesLeft: StreakService.maxRecoveries,
    atRisk: false,
    todayKey: '',
  );
}

/// Streak mendengarkan harian.
///
/// * Dimulai dari 0.
/// * Hari dihitung menurut WIB (UTC+7); pergantian hari tepat pukul 00.00 WIB.
/// * Satu hari dihitung bila total mendengarkan >= [qualifySeconds] detik.
/// * Jika ada hari yang terlewat, streak otomatis dipulihkan selama selisih
///   hari <= sisa kuota pemulihan. Kuota maksimal 5 per hari WIB dan
///   di-reset setiap 00.00 WIB. Bila selisih melebihi kuota, streak
///   mulai lagi dari 1.
class StreakService {
  StreakService._();
  static final StreakService instance = StreakService._();

  static const int maxRecoveries = 5;
  static const int qualifySeconds = 30;
  static const Duration _wib = Duration(hours: 7);

  final ValueNotifier<StreakState> state =
      ValueNotifier<StreakState>(StreakState.empty);

  int _count = 0;
  int _best = 0;
  String? _lastDay; // hari WIB terakhir yang terhitung
  String _quotaDay = ''; // hari WIB berlakunya _recoveriesUsed
  int _recoveriesUsed = 0;
  String _secondsDay = '';
  int _secondsToday = 0;

  bool _loaded = false;

  // ---- sinkron akun (user_metadata Supabase) ----
  String? _uid; // akun pemilik streak lokal
  String? _lastPushed;
  StreamSubscription<AuthState>? _authSub;
  Timer? _authRetry;
  int _authTries = 0;
  Timer? _ticker;
  Timer? _midnight;
  StreamSubscription<bool>? _sub;
  bool _playing = false;
  File? _file;

  // ---- waktu WIB ----------------------------------------------------------

  static DateTime _nowWib([DateTime? now]) =>
      (now ?? DateTime.now()).toUtc().add(_wib);

  static String _key(DateTime wib) =>
      '${wib.year.toString().padLeft(4, '0')}-'
      '${wib.month.toString().padLeft(2, '0')}-'
      '${wib.day.toString().padLeft(2, '0')}';

  static DateTime _parse(String key) {
    final a = key.split('-').map(int.parse).toList();
    return DateTime.utc(a[0], a[1], a[2]);
  }

  static int _daysBetween(String from, String to) =>
      _parse(to).difference(_parse(from)).inDays;

  String get _today => _key(_nowWib());

  // ---- siklus hidup -------------------------------------------------------

  Future<void> init() async {
    if (_loaded) return;
    try {
      final dir = await getApplicationSupportDirectory();
      _file = File(p.join(dir.path, 'streak.json'));
      if (await _file!.exists()) {
        final j = jsonDecode(await _file!.readAsString());
        if (j is Map) {
          _count = (j['count'] as num?)?.toInt() ?? 0;
          _best = (j['best'] as num?)?.toInt() ?? 0;
          _lastDay = j['lastDay'] as String?;
          _uid = j['uid'] as String?;
          _quotaDay = (j['quotaDay'] as String?) ?? '';
          _recoveriesUsed = (j['recoveriesUsed'] as num?)?.toInt() ?? 0;
          _secondsDay = (j['secondsDay'] as String?) ?? '';
          _secondsToday = (j['secondsToday'] as num?)?.toInt() ?? 0;
        }
      }
    } catch (e) {
      log('Gagal memuat streak: $e', name: 'StreakService');
    }
    _loaded = true;
    _listenAccount();
    _rollover();
    _publish();
    _scheduleMidnight();
  }

  /// Dengarkan status putar. Panggil sekali saat player dibuat.
  void attach(Stream<bool> playingStream) {
    unawaited(init());
    _sub?.cancel();
    _sub = playingStream.listen((playing) {
      _playing = playing;
      _syncTicker();
    });
  }

  void _syncTicker() {
    _ticker?.cancel();
    if (!_playing) return;
    _ticker = Timer.periodic(const Duration(seconds: 5), (_) => _tick(5));
  }

  void _tick(int seconds) {
    if (!_loaded) return;
    _rollover();
    final today = _today;
    if (_secondsDay != today) {
      _secondsDay = today;
      _secondsToday = 0;
    }
    if (_lastDay == today) return; // sudah terhitung hari ini
    _secondsToday += seconds;
    if (_secondsToday >= qualifySeconds) {
      _countToday(today);
    } else {
      _publish();
    }
  }

  void _countToday(String today) {
    if (_lastDay == null) {
      _count = 1;
    } else {
      final gap = _daysBetween(_lastDay!, today);
      if (gap == 1) {
        _count += 1;
      } else if (gap > 1) {
        final missed = gap - 1;
        final left = maxRecoveries - _recoveriesUsed;
        if (missed <= left) {
          // Pemulihan: hari yang terlewat dijembatani, streak berlanjut.
          _recoveriesUsed += missed;
          _count += 1;
        } else {
          _count = 1; // tidak bisa dipulihkan
        }
      }
    }
    _lastDay = today;
    if (_count > _best) _best = _count;
    _publish();
    unawaited(_save());
  }

  /// Reset kuota pemulihan saat hari WIB berganti.
  void _rollover() {
    final today = _today;
    if (_quotaDay != today) {
      _quotaDay = today;
      _recoveriesUsed = 0;
    }
    if (_secondsDay != today) {
      _secondsDay = today;
      _secondsToday = 0;
    }
    // Streak yang sudah tak mungkin dipulihkan ditampilkan sebagai 0.
    if (_lastDay != null) {
      final gap = _daysBetween(_lastDay!, today);
      if (gap > 1 && (gap - 1) > maxRecoveries) {
        _count = 0;
      }
    }
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = _nowWib();
    final next = DateTime.utc(now.year, now.month, now.day + 1);
    final wait = next.difference(now) + const Duration(seconds: 1);
    _midnight = Timer(wait, () {
      _rollover();
      _publish();
      unawaited(_save());
      _scheduleMidnight();
    });
  }

  void _publish() {
    final today = _today;
    final listened = _lastDay == today;
    final gap = _lastDay == null ? 0 : _daysBetween(_lastDay!, today);
    final shown = gap > 1 && (gap - 1) > maxRecoveries ? 0 : _count;
    state.value = StreakState(
      count: shown,
      best: _best,
      listenedToday: listened,
      recoveriesLeft: (maxRecoveries - _recoveriesUsed).clamp(0, maxRecoveries),
      atRisk: shown > 0 && !listened,
      todayKey: today,
    );
  }

  Future<void> _save() async {
    unawaited(_pushToCloud());
    final f = _file;
    if (f == null) return;
    try {
      await f.writeAsString(jsonEncode({
        'count': _count,
        'best': _best,
        'lastDay': _lastDay,
        'quotaDay': _quotaDay,
        'recoveriesUsed': _recoveriesUsed,
        'secondsDay': _secondsDay,
        'secondsToday': _secondsToday,
        'uid': _uid,
      }));
    } catch (e) {
      log('Gagal menyimpan streak: $e', name: 'StreakService');
    }
  }

    void _listenAccount() {
    _authRetry?.cancel();
    try {
      final auth = Supabase.instance.client.auth;
      _authSub?.cancel();
      _authSub = auth.onAuthStateChange.listen((e) {
        if (e.session?.user != null) unawaited(_syncAccount());
      });
      unawaited(_syncAccount());
    } catch (_) {
      // Supabase belum siap: coba lagi beberapa kali.
      if (++_authTries <= 6) {
        _authRetry = Timer(const Duration(seconds: 10), _listenAccount);
      }
    }
  }

  /// Gabungkan streak lokal dengan streak akun. Akun berbeda tidak mewarisi streak akun lain.
  Future<void> _syncAccount() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null || !_loaded) return;
      final raw = user.userMetadata?['vynora_streak'];
      final cloud = raw is Map ? raw : null;
      final cCount = (cloud?['count'] as num?)?.toInt() ?? 0;
      final cBest = (cloud?['best'] as num?)?.toInt() ?? 0;
      final cLast = cloud?['lastDay'] as String?;
      if (_uid != null && _uid != user.id) {
        _count = cCount;
        _best = cBest;
        _lastDay = cLast;
        _recoveriesUsed = 0;
        _secondsToday = 0;
      } else {
        final cloudNewer = cLast != null &&
            (_lastDay == null ||
                cLast.compareTo(_lastDay!) > 0 ||
                (cLast == _lastDay && cCount > _count));
        if (cloudNewer) {
          _count = cCount;
          _lastDay = cLast;
        }
        if (cBest > _best) _best = cBest;
      }
      if (_count > _best) _best = _count;
      _uid = user.id;
      _lastPushed = (cCount == _count && cBest == _best && cLast == _lastDay) ? '$_count|$_best|$_lastDay' : null;
      _rollover();
      _publish();
      await _save();
    } catch (e) {
      log('Sinkron streak gagal: $e', name: 'StreakService');
    }
  }

  Future<void> _pushToCloud() async {
    try {
      final auth = Supabase.instance.client.auth;
      final user = auth.currentUser;
      if (user == null || _uid != user.id) return;
      final sig = '$_count|$_best|$_lastDay';
      if (sig == _lastPushed) return;
      await auth.updateUser(UserAttributes(data: {
        'vynora_streak': {'count': _count, 'best': _best, 'lastDay': _lastDay},
      }));
      _lastPushed = sig;
    } catch (e) {
      log('Gagal mengirim streak ke akun: $e', name: 'StreakService');
    }
  }

  Future<void> dispose() async {
    _authRetry?.cancel();
    await _authSub?.cancel();
    _ticker?.cancel();
    _midnight?.cancel();
    await _sub?.cancel();
  }
}
