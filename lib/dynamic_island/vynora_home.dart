import 'package:flutter/services.dart';

/// Status fitur layar utama (Dynamic Island + widget) dari sisi Android.
class HomeStatus {
  const HomeStatus({
    required this.supported,
    required this.hasPermission,
    required this.enabled,
    required this.running,
    required this.offsetDp,
    required this.canPinWidget,
    required this.widgetCount,
    this.widgets = const <String, int>{},
    this.themeId = 0,
    this.pauseMode = 0,
  });

  final bool supported;
  final bool hasPermission;
  final bool enabled;
  final bool running;
  final int offsetDp;
  final bool canPinWidget;
  final int widgetCount;

  /// Jumlah widget terpasang per jenis: player, streak, stats, clock, cover.
  final Map<String, int> widgets;

  /// Tema kaca widget (0 Aurora, 1 Midnight, 2 Ocean, 3 Rose, 4 Mono).
  final int themeId;

  /// 0 = sembunyi 8 dtk setelah dijeda, 1 = 30 dtk, 2 = selalu tampil.
  final int pauseMode;

  static const HomeStatus empty = HomeStatus(
    supported: false,
    hasPermission: false,
    enabled: false,
    running: false,
    offsetDp: 0,
    canPinWidget: false,
    widgetCount: 0,
  );

  factory HomeStatus.fromMap(Map<String, dynamic> m) {
    return HomeStatus(
      supported: m['supported'] == true,
      hasPermission: m['hasPermission'] == true,
      enabled: m['enabled'] == true,
      running: m['running'] == true,
      offsetDp: (m['offsetDp'] as num?)?.toInt() ?? 0,
      canPinWidget: m['canPinWidget'] == true,
      widgetCount: (m['widgetCount'] as num?)?.toInt() ?? 0,
      widgets: <String, int>{
        if (m['widgets'] is Map)
          for (final e in (m['widgets'] as Map).entries)
            e.key.toString(): (e.value as num?)?.toInt() ?? 0,
      },
      themeId: (m['themeId'] as num?)?.toInt() ?? 0,
      pauseMode: (m['pauseMode'] as num?)?.toInt() ?? 0,
    );
  }

  /// Island benar-benar aktif: dinyalakan pengguna dan izin overlay sudah ada.
  bool get active => enabled && hasPermission;
}

/// Statistik mendengarkan (dihitung di perangkat) untuk streak dan grafik 7 hari.
class HomeStats {
  const HomeStats({
    required this.streak,
    required this.best,
    required this.todayMs,
    required this.totalMs,
    required this.weekMs,
    required this.weekInitials,
    required this.goalMs,
  });

  final int streak;
  final int best;
  final int todayMs;
  final int totalMs;
  final List<int> weekMs;
  final List<String> weekInitials;
  final int goalMs;

  static const HomeStats empty = HomeStats(
    streak: 0,
    best: 0,
    todayMs: 0,
    totalMs: 0,
    weekMs: <int>[0, 0, 0, 0, 0, 0, 0],
    weekInitials: <String>['S', 'S', 'R', 'K', 'J', 'S', 'M'],
    goalMs: 60000,
  );

  factory HomeStats.fromMap(Map<dynamic, dynamic> m) {
    List<int> ints(Object? v) =>
        v is List ? v.map((e) => (e as num).toInt()).toList() : <int>[];
    final w = ints(m['weekMs']);
    final ini = m['weekInitials'] is List
        ? (m['weekInitials'] as List).map((e) => e.toString()).toList()
        : <String>[];
    return HomeStats(
      streak: (m['streak'] as num?)?.toInt() ?? 0,
      best: (m['best'] as num?)?.toInt() ?? 0,
      todayMs: (m['todayMs'] as num?)?.toInt() ?? 0,
      totalMs: (m['totalMs'] as num?)?.toInt() ?? 0,
      weekMs: w.length == 7 ? w : empty.weekMs,
      weekInitials: ini.length == 7 ? ini : empty.weekInitials,
      goalMs: (m['goalMs'] as num?)?.toInt() ?? 60000,
    );
  }

  int get todayMinutes => todayMs ~/ 60000;
  bool get countedToday => todayMs >= goalMs;
}

/// Pembungkus MethodChannel `vynora/home`. Tidak membuat audio player:
/// kontrol musik tetap lewat MediaSession audio_service yang sudah ada.
class VynoraHome {
  VynoraHome._();

  static const MethodChannel _channel = MethodChannel('vynora/home');

  static Future<HomeStatus> status() async {
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>('status');
      return m == null ? HomeStatus.empty : HomeStatus.fromMap(m);
    } on PlatformException {
      return HomeStatus.empty;
    } on MissingPluginException {
      return HomeStatus.empty;
    }
  }

  static Future<HomeStatus> setEnabled(bool enabled) async {
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>(
        'setEnabled',
        <String, dynamic>{'enabled': enabled},
      );
      return m == null ? HomeStatus.empty : HomeStatus.fromMap(m);
    } on PlatformException {
      return status();
    } on MissingPluginException {
      return HomeStatus.empty;
    }
  }

  /// Membuka layar izin "Tampil di atas aplikasi lain".
  static Future<void> requestPermission() => _invoke('requestPermission');

  static Future<void> openAppSettings() => _invoke('openAppSettings');

  static Future<void> setOffset(int offsetDp) =>
      _invoke('setOffset', <String, dynamic>{'offsetDp': offsetDp});

  /// Menampilkan island beberapa detik (lagu saat ini, atau contoh bila tidak ada).
  static Future<bool> preview() async => (await _invoke('preview')) == true;

  /// Meminta Android memasang widget. [kind]: player, streak, stats, clock, cover.
  static Future<bool> pinWidget([String kind = 'player']) async =>
      (await _invoke('pinWidget', <String, dynamic>{'kind': kind})) == true;

  static Future<HomeStatus> setTheme(int id) async {
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>(
        'setTheme',
        <String, dynamic>{'id': id},
      );
      return m == null ? HomeStatus.empty : HomeStatus.fromMap(m);
    } on PlatformException {
      return status();
    } on MissingPluginException {
      return HomeStatus.empty;
    }
  }

  static Future<HomeStatus> setPauseMode(int mode) async {
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>(
        'setPauseMode',
        <String, dynamic>{'mode': mode},
      );
      return m == null ? HomeStatus.empty : HomeStatus.fromMap(m);
    } on PlatformException {
      return status();
    } on MissingPluginException {
      return HomeStatus.empty;
    }
  }

  static Future<HomeStats> stats() async {
    try {
      final m = await _channel.invokeMapMethod<dynamic, dynamic>('stats');
      return m == null ? HomeStats.empty : HomeStats.fromMap(m);
    } on PlatformException {
      return HomeStats.empty;
    } on MissingPluginException {
      return HomeStats.empty;
    }
  }

  static Future<Object?> _invoke(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<Object?>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
