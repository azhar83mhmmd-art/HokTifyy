import 'dart:async';
import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:streambeats/core/island/island_settings.dart';
import 'package:streambeats/services/streambeats_player.dart';
import 'package:streambeats/utils/pallete_generator.dart';

/// Pintu ke kode native Android (overlay "di atas aplikasi lain").
/// Semua metode aman dipanggil di platform lain / saat plugin belum
/// didaftarkan: hasilnya false / kosong.
class IslandBridge {
  IslandBridge._();
  static final IslandBridge instance = IslandBridge._();

  static const _ch = MethodChannel('vynora/dynamic_island');

  bool get supported => !kIsWeb && Platform.isAndroid;

  /// false bila kode native belum dipasang di MainActivity.
  bool pluginMissing = false;

  Future<T?> _call<T>(String method, [Object? args]) async {
    if (!supported) return null;
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      pluginMissing = true;
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> hasPermission() async =>
      (await _call<bool>('hasPermission')) ?? false;

  Future<void> requestPermission() => _call<void>('requestPermission');

  Future<void> push(Map<String, Object?> state) => _call<void>('update', state);

  Future<void> hide() => _call<void>('hide');

  /// Daftar widget layar utama yang dimiliki aplikasi ini.
  Future<List<({String label, String className})>> listWidgets() async {
    final raw = await _call<List<Object?>>('listWidgets');
    if (raw == null) return const [];
    return [
      for (final e in raw)
        if (e is Map)
          (label: '${e['label']}', className: '${e['className']}'),
    ];
  }

  /// Minta peluncur (launcher) memasang widget ke layar utama.
  Future<bool> pinWidget(String className) async =>
      (await _call<bool>('pinWidget', {'className': className})) ?? false;

  /// Laju layar saat ini dan tertinggi yang didukung (Hz); null bila tidak diketahui.
  Future<({double current, double max})?> refreshInfo() async {
    final m = await _call<Map<Object?, Object?>>('refreshInfo');
    if (m == null) return null;
    final cur = (m['current'] as num?)?.toDouble();
    final max = (m['max'] as num?)?.toDouble();
    if (cur == null || max == null) return null;
    return (current: cur, max: max);
  }

  /// true = izinkan 90/120 Hz bila ada; false = batasi ke sekitar 60 Hz.
  Future<bool> setHighRefresh(bool enabled) async =>
      (await _call<bool>('setHighRefresh', {'enabled': enabled})) ?? false;

  void setActionHandler(Future<void> Function(String action) onAction) {
    if (!supported) return;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'action') await onAction('${call.arguments}');
      return null;
    });
  }
}

/// Menyinkronkan lagu yang sedang diputar + pengaturan ke overlay.
/// Panggil `IslandController.instance.attach(player)` sekali (aman diulang).
class IslandController with WidgetsBindingObserver {
  IslandController._();
  static final IslandController instance = IslandController._();

  StreamBeatsMusicPlayer? _player;
  StreamSubscription<MediaItem?>? _mediaSub;
  StreamSubscription<bool>? _playSub;
  bool _foreground = true;
  bool _playing = false;
  MediaItem? _item;
  Color? _coverColor;
  String? _coverFor;

  void attach(StreamBeatsMusicPlayer player) {
    if (identical(_player, player)) return;
    _detach();
    _player = player;
    IslandSettings.instance.ensureLoaded().then((_) {
      IslandSettings.instance.config.addListener(_push);
      _push();
    });
    WidgetsBinding.instance.addObserver(this);
    _foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

    _item = player.mediaItem.valueOrNull;
    _playing = player.engine.playing;
    _mediaSub = player.mediaItem.listen((mi) {
      _item = mi;
      _loadCoverColor(mi?.artUri?.toString());
      _push();
    });
    _playSub = player.engine.playingStream.listen((p) {
      _playing = p;
      _push();
    });
    _loadCoverColor(_item?.artUri?.toString());

    IslandBridge.instance.setActionHandler((action) async {
      final pl = _player;
      if (pl == null) return;
      switch (action) {
        case 'playPause':
          if (pl.engine.playing) {
            await pl.pause();
          } else {
            await pl.play();
          }
        case 'next':
          await pl.skipToNext();
        case 'prev':
          await pl.skipToPrevious();
      }
    });
  }

  void _detach() {
    _mediaSub?.cancel();
    _playSub?.cancel();
    IslandSettings.instance.config.removeListener(_push);
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _push();
  }

  Future<void> _loadCoverColor(String? url) async {
    if (url == null || url.isEmpty || url == _coverFor) return;
    _coverFor = url;
    try {
      final palette = await getPalleteFromImage(url);
      if (_coverFor != url) return;
      _coverColor =
          palette.vibrantColor?.color ?? palette.dominantColor?.color;
      _push();
    } catch (_) {}
  }

  /// Dipanggil layar pengaturan agar kapsul langsung mengikuti perubahan.
  void refresh() => _push();

  void _push() {
    final c = IslandSettings.instance.config.value;
    final mi = _item;
    final systemDark = WidgetsBinding
            .instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
    final a = resolveIslandAppearance(c,
        cover: _coverColor, systemDark: systemDark);

    IslandBridge.instance.push({
      'enabled': c.enabled,
      'foreground': _foreground,
      'hasTrack': mi != null,
      'playing': _playing,
      'title': mi?.title ?? '',
      'artist': mi?.artist ?? '',
      'coverUrl': mi?.artUri?.toString() ?? '',
      'trackToken': '${mi?.id}',
      'bg': a.bg.toARGB32(),
      'bg2': a.bg2?.toARGB32() ?? 0,
      'fg': a.fg.toARGB32(),
      'accent': a.accent.toARGB32(),
      'stroke': a.stroke.toARGB32(),
      'blur': a.blur,
      'glow': c.glow,
      'heightDp': c.heightDp,
      'widthDp': c.widthDp,
      'cornerDp': c.cornerDp,
      'topDp': c.topDp,
      'coverShape': c.coverShape.name,
      'touch': c.touch.name,
      'card': c.card.name,
      'onPause': c.onPause.name,
      'flashOnChange': c.flashOnChange,
      'animate': c.animate,
    });
  }
}
