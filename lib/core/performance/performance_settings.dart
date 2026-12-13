import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streambeats/core/widgets/vynora_ui.dart';

/// Mode performa. [auto] mengikuti hasil Tes ponsel; [custom] membuka
/// pengaturan Rincian agar bisa diubah satu per satu.
enum PerfMode { auto, balanced, max, saver, custom }

/// Kualitas sampul: [saver] memakai gambar resolusi rendah.
enum CoverImageQuality { saver, normal }

class DeviceTestResult {
  const DeviceTestResult({
    required this.level,
    required this.frames,
    required this.p90Ms,
  });

  /// null = data frame belum cukup untuk menyimpulkan.
  final PerfMode? level;
  final int frames;
  final double p90Ms;
}

class _Preset {
  const _Preset({
    required this.blur,
    required this.lens,
    required this.lyricBlur,
    required this.movingCover,
    required this.smooth,
    required this.highRefresh,
    required this.image,
    required this.preload,
    required this.videoHeight,
  });

  final bool blur, lens, lyricBlur, movingCover, smooth, highRefresh, preload;
  final CoverImageQuality image;
  final int videoHeight;
}

const _presetMax = _Preset(
  blur: true,
  lens: true,
  lyricBlur: true,
  movingCover: true,
  smooth: true,
  highRefresh: true,
  image: CoverImageQuality.normal,
  preload: true,
  videoHeight: 1080,
);

const _presetBalanced = _Preset(
  blur: true,
  lens: false,
  lyricBlur: true,
  movingCover: true,
  smooth: true,
  highRefresh: false,
  image: CoverImageQuality.normal,
  preload: true,
  videoHeight: 720,
);

const _presetSaver = _Preset(
  blur: false,
  lens: false,
  lyricBlur: false,
  movingCover: false,
  smooth: false,
  highRefresh: false,
  image: CoverImageQuality.saver,
  preload: false,
  videoHeight: 720,
);

/// Satu-satunya sumber kebenaran untuk pengaturan Performa.
///
/// Komponen lain cukup membaca / mendengarkan notifier di sini. Nilai
/// disimpan otomatis ke SharedPreferences. Panggil [ensureLoaded] sekali
/// (aman dipanggil berkali-kali) sebelum membaca nilai.
class PerformanceSettings {
  PerformanceSettings._();
  static final PerformanceSettings instance = PerformanceSettings._();

  static const _k = 'vynora_perf_';

  final ValueNotifier<PerfMode> mode = ValueNotifier(PerfMode.auto);

  /// Level yang dipakai saat mode Otomatis (hasil Tes ponsel terakhir).
  final ValueNotifier<PerfMode> autoResolved = ValueNotifier(PerfMode.balanced);

  /// p90 waktu frame (ms) dari Tes ponsel terakhir; null = belum pernah diuji.
  final ValueNotifier<double?> lastP90Ms = ValueNotifier(null);

  // Efek. blurGlass / glassLens / smoothAnim berbagi objek dengan VynoraFx
  // sehingga komponen kaca & animasi langsung bereaksi.
  final ValueNotifier<bool> blurGlass = VynoraFx.glassBlur;
  final ValueNotifier<bool> glassLens = VynoraFx.glassLens;
  final ValueNotifier<bool> smoothAnim = VynoraFx.smoothMotion;
  final ValueNotifier<bool> lyricBlur = ValueNotifier(true);
  final ValueNotifier<bool> movingCover = ValueNotifier(true);
  final ValueNotifier<bool> highRefresh = ValueNotifier(true);
  final ValueNotifier<bool> preloadScreens = ValueNotifier(true);
  final ValueNotifier<CoverImageQuality> imageQuality =
      ValueNotifier(CoverImageQuality.normal);

  /// Tinggi video Story yang dibagikan: 720 atau 1080.
  final ValueNotifier<int> sharedVideoHeight = ValueNotifier(1080);

  late final List<Listenable> _all = [
    mode,
    autoResolved,
    lastP90Ms,
    blurGlass,
    glassLens,
    smoothAnim,
    lyricBlur,
    movingCover,
    highRefresh,
    preloadScreens,
    imageQuality,
    sharedVideoHeight,
  ];

  /// Gabungan semua nilai: untuk membangun ulang UI yang bergantung padanya.
  late final Listenable any = Listenable.merge(_all);

  /// Hanya yang memengaruhi tampilan pemutar (sampul).
  late final Listenable appearance =
      Listenable.merge([movingCover, smoothAnim, imageQuality]);

  Future<void>? _loading;
  SharedPreferences? _prefs;

  PerfMode get effectiveMode =>
      mode.value == PerfMode.auto ? autoResolved.value : mode.value;

  Future<void> ensureLoaded() => _loading ??= _load().then((_) {
        highRefresh.addListener(_applyRefreshRate);
        _applyRefreshRate();
      });

  Future<void> _applyRefreshRate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      highRefresh.value
          ? await FlutterDisplayMode.setHighRefreshRate()
          : await FlutterDisplayMode.setLowRefreshRate();
    } catch (_) {
      // Perangkat hanya punya satu mode layar.
    }
  }

  Future<void> _load() async {
    try {
      final p = _prefs = await SharedPreferences.getInstance();
      mode.value = _enumOf(PerfMode.values, p.getString('${_k}mode'),
          PerfMode.auto);
      final auto = _enumOf(PerfMode.values, p.getString('${_k}auto'),
          PerfMode.balanced);
      autoResolved.value =
          (auto == PerfMode.auto || auto == PerfMode.custom)
              ? PerfMode.balanced
              : auto;
      lastP90Ms.value = p.getDouble('${_k}p90');

      if (mode.value == PerfMode.custom) {
        blurGlass.value = p.getBool('${_k}blur') ?? true;
        glassLens.value = p.getBool('${_k}lens') ?? true;
        lyricBlur.value = p.getBool('${_k}lyric') ?? true;
        movingCover.value = p.getBool('${_k}moving') ?? true;
        smoothAnim.value = p.getBool('${_k}smooth') ?? true;
        highRefresh.value = p.getBool('${_k}refresh') ?? true;
        preloadScreens.value = p.getBool('${_k}preload') ?? true;
        imageQuality.value = _enumOf(CoverImageQuality.values,
            p.getString('${_k}image'), CoverImageQuality.normal);
        sharedVideoHeight.value = p.getInt('${_k}video') ?? 1080;
      } else {
        _applyPreset(effectiveMode);
      }
    } catch (_) {
      // Penyimpanan gagal dibaca: pakai nilai bawaan, tetap berjalan.
    }
    for (final l in _all) {
      l.addListener(_save);
    }
  }

  static T _enumOf<T extends Enum>(List<T> values, String? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    try {
      await p.setString('${_k}mode', mode.value.name);
      await p.setString('${_k}auto', autoResolved.value.name);
      final ms = lastP90Ms.value;
      if (ms != null) await p.setDouble('${_k}p90', ms);
      await p.setBool('${_k}blur', blurGlass.value);
      await p.setBool('${_k}lens', glassLens.value);
      await p.setBool('${_k}lyric', lyricBlur.value);
      await p.setBool('${_k}moving', movingCover.value);
      await p.setBool('${_k}smooth', smoothAnim.value);
      await p.setBool('${_k}refresh', highRefresh.value);
      await p.setBool('${_k}preload', preloadScreens.value);
      await p.setString('${_k}image', imageQuality.value.name);
      await p.setInt('${_k}video', sharedVideoHeight.value);
    } catch (_) {}
  }

  _Preset _presetOf(PerfMode m) => switch (m) {
        PerfMode.max => _presetMax,
        PerfMode.saver => _presetSaver,
        _ => _presetBalanced,
      };

  void _applyPreset(PerfMode m) {
    final p = _presetOf(m);
    blurGlass.value = p.blur;
    glassLens.value = p.lens;
    lyricBlur.value = p.lyricBlur;
    movingCover.value = p.movingCover;
    smoothAnim.value = p.smooth;
    highRefresh.value = p.highRefresh;
    imageQuality.value = p.image;
    preloadScreens.value = p.preload;
    sharedVideoHeight.value = p.videoHeight;
  }

  /// Ganti mode. Preset menimpa semua efek; Kustom mempertahankan nilai kini.
  void setMode(PerfMode m) {
    mode.value = m;
    if (m != PerfMode.custom) _applyPreset(effectiveMode);
  }

  /// Jumlah efek yang sedang aktif dari total [effectCount].
  static const effectCount = 9;

  List<bool> get activeFlags => [
        blurGlass.value,
        glassLens.value,
        lyricBlur.value,
        movingCover.value,
        smoothAnim.value,
        highRefresh.value,
        imageQuality.value == CoverImageQuality.normal,
        preloadScreens.value,
        sharedVideoHeight.value >= 1080,
      ];

  int get activeCount => activeFlags.where((e) => e).length;

  /// Mengukur waktu frame nyata selama [duration]. Harus ada animasi yang
  /// berjalan di layar selama pengujian agar frame benar-benar dibuat.
  Future<DeviceTestResult> runDeviceTest({
    Duration duration = const Duration(seconds: 3),
  }) async {
    final spans = <int>[];
    void onTimings(List<FrameTiming> t) {
      for (final f in t) {
        spans.add(f.totalSpan.inMicroseconds);
      }
    }

    SchedulerBinding.instance.addTimingsCallback(onTimings);
    await Future<void>.delayed(duration + const Duration(milliseconds: 400));
    SchedulerBinding.instance.removeTimingsCallback(onTimings);

    if (spans.length < 20) {
      return DeviceTestResult(level: null, frames: spans.length, p90Ms: 0);
    }
    spans.sort();
    final idx = (spans.length * 0.9).floor().clamp(0, spans.length - 1);
    final p90 = spans[idx] / 1000.0;
    final level = p90 <= 10
        ? PerfMode.max
        : p90 <= 16
            ? PerfMode.balanced
            : PerfMode.saver;

    lastP90Ms.value = p90;
    autoResolved.value = level;
    if (mode.value == PerfMode.auto) _applyPreset(level);
    return DeviceTestResult(level: level, frames: spans.length, p90Ms: p90);
  }
}
