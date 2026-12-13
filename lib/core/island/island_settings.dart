import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Gaya latar kapsul.
enum IslandStyle { black, white, auto, glassBlur, glassClear, cover, gradient }

enum IslandPreset { night, day, dew, crystal, dusk, custom }

enum IslandShape { pill, rounded, square }

enum IslandSize { small, medium, large }

enum IslandCoverShape { box, circle, soft }

enum IslandTouch { openCard, openApp, playPause }

/// Kartu yang terbuka saat kapsul diketuk.
enum IslandCardMode { card, compact }

enum IslandOnPause { stay, shrink, hide }

T _enumOf<T extends Enum>(List<T> v, Object? name, T fallback) {
  for (final e in v) {
    if (e.name == name) return e;
  }
  return fallback;
}

@immutable
class IslandConfig {
  const IslandConfig({
    this.enabled = false,
    this.style = IslandStyle.black,
    this.preset = IslandPreset.night,
    this.accent = const Color(0xFFFFB454),
    this.glow = 0.5,
    this.opacity = 1.0,
    this.blur = true,
    this.shape = IslandShape.pill,
    this.size = IslandSize.medium,
    this.topDp = 8,
    this.coverShape = IslandCoverShape.box,
    this.touch = IslandTouch.openCard,
    this.card = IslandCardMode.card,
    this.onPause = IslandOnPause.stay,
    this.flashOnChange = true,
    this.animate = true,
  });

  final bool enabled;
  final IslandStyle style;
  final IslandPreset preset;
  final Color accent;

  /// 0..1, kekuatan cahaya aksen di sekitar kapsul.
  final double glow;

  /// 0.3..1, transparansi latar kapsul.
  final double opacity;
  final bool blur;
  final IslandShape shape;
  final IslandSize size;

  /// Jarak kapsul dari tepi atas layar (dp).
  final double topDp;
  final IslandCoverShape coverShape;
  final IslandTouch touch;
  final IslandCardMode card;
  final IslandOnPause onPause;

  /// Tampilkan kartu sebentar saat lagu diganti.
  final bool flashOnChange;
  final bool animate;

  double get heightDp => switch (size) {
        IslandSize.small => 32,
        IslandSize.medium => 38,
        IslandSize.large => 46,
      };

  double get widthDp => switch (size) {
        IslandSize.small => 150,
        IslandSize.medium => 180,
        IslandSize.large => 220,
      };

  double get cornerDp => switch (shape) {
        IslandShape.pill => heightDp / 2,
        IslandShape.rounded => 14,
        IslandShape.square => 8,
      };

  IslandConfig copyWith({
    bool? enabled,
    IslandStyle? style,
    IslandPreset? preset,
    Color? accent,
    double? glow,
    double? opacity,
    bool? blur,
    IslandShape? shape,
    IslandSize? size,
    double? topDp,
    IslandCoverShape? coverShape,
    IslandTouch? touch,
    IslandCardMode? card,
    IslandOnPause? onPause,
    bool? flashOnChange,
    bool? animate,
  }) =>
      IslandConfig(
        enabled: enabled ?? this.enabled,
        style: style ?? this.style,
        preset: preset ?? this.preset,
        accent: accent ?? this.accent,
        glow: glow ?? this.glow,
        opacity: opacity ?? this.opacity,
        blur: blur ?? this.blur,
        shape: shape ?? this.shape,
        size: size ?? this.size,
        topDp: topDp ?? this.topDp,
        coverShape: coverShape ?? this.coverShape,
        touch: touch ?? this.touch,
        card: card ?? this.card,
        onPause: onPause ?? this.onPause,
        flashOnChange: flashOnChange ?? this.flashOnChange,
        animate: animate ?? this.animate,
      );

  /// Terapkan preset "Siap pakai" (gaya + aksen + transparansi + blur).
  IslandConfig withPreset(IslandPreset p) => switch (p) {
        IslandPreset.night => copyWith(
            preset: p,
            style: IslandStyle.black,
            accent: const Color(0xFFFFB454),
            opacity: 1.0,
            glow: 0.5),
        IslandPreset.day => copyWith(
            preset: p,
            style: IslandStyle.white,
            accent: const Color(0xFF8B5E34),
            opacity: 1.0,
            glow: 0.2),
        IslandPreset.dew => copyWith(
            preset: p,
            style: IslandStyle.glassBlur,
            accent: const Color(0xFFFFFFFF),
            opacity: 0.8,
            blur: true,
            glow: 0.3),
        IslandPreset.crystal => copyWith(
            preset: p,
            style: IslandStyle.glassClear,
            accent: const Color(0xFF5CE1E6),
            opacity: 0.7,
            blur: true,
            glow: 0.6),
        IslandPreset.dusk => copyWith(
            preset: p,
            style: IslandStyle.gradient,
            accent: const Color(0xFFFFA45C),
            opacity: 0.95,
            glow: 0.7),
        IslandPreset.custom => copyWith(preset: p),
      };

  Map<String, Object?> toJson() => {
        'enabled': enabled,
        'style': style.name,
        'preset': preset.name,
        'accent': accent.toARGB32(),
        'glow': glow,
        'opacity': opacity,
        'blur': blur,
        'shape': shape.name,
        'size': size.name,
        'topDp': topDp,
        'coverShape': coverShape.name,
        'touch': touch.name,
        'card': card.name,
        'onPause': onPause.name,
        'flashOnChange': flashOnChange,
        'animate': animate,
      };

  factory IslandConfig.fromJson(Map<String, Object?> j) {
    const d = IslandConfig();
    double num0(Object? v, double f) => v is num ? v.toDouble() : f;
    return IslandConfig(
      enabled: j['enabled'] as bool? ?? d.enabled,
      style: _enumOf(IslandStyle.values, j['style'], d.style),
      preset: _enumOf(IslandPreset.values, j['preset'], d.preset),
      accent: Color(j['accent'] is int ? j['accent'] as int : d.accent.toARGB32()),
      glow: num0(j['glow'], d.glow).clamp(0.0, 1.0),
      opacity: num0(j['opacity'], d.opacity).clamp(0.3, 1.0),
      blur: j['blur'] as bool? ?? d.blur,
      shape: _enumOf(IslandShape.values, j['shape'], d.shape),
      size: _enumOf(IslandSize.values, j['size'], d.size),
      topDp: num0(j['topDp'], d.topDp).clamp(0.0, 120.0),
      coverShape: _enumOf(IslandCoverShape.values, j['coverShape'], d.coverShape),
      touch: _enumOf(IslandTouch.values, j['touch'], d.touch),
      card: _enumOf(IslandCardMode.values, j['card'], d.card),
      onPause: _enumOf(IslandOnPause.values, j['onPause'], d.onPause),
      flashOnChange: j['flashOnChange'] as bool? ?? d.flashOnChange,
      animate: j['animate'] as bool? ?? d.animate,
    );
  }
}

/// Warna akhir kapsul. Dipakai SAMA oleh pratinjau Flutter dan overlay Android
/// sehingga keduanya selalu identik.
@immutable
class IslandAppearance {
  const IslandAppearance({
    required this.bg,
    this.bg2,
    required this.fg,
    required this.accent,
    required this.stroke,
    required this.blur,
  });

  final Color bg;
  final Color? bg2;
  final Color fg;
  final Color accent;
  final Color stroke;
  final bool blur;
}

IslandAppearance resolveIslandAppearance(
  IslandConfig c, {
  Color? cover,
  required bool systemDark,
}) {
  final op = c.opacity;
  Color tintOf(Color base, double lightness) {
    final hsl = HSLColor.fromColor(base);
    return hsl
        .withSaturation(hsl.saturation.clamp(0.25, 0.7).toDouble())
        .withLightness(lightness)
        .toColor();
  }

  IslandAppearance dark(Color bg, {Color? bg2}) => IslandAppearance(
        bg: bg.withValues(alpha: op),
        bg2: bg2?.withValues(alpha: op),
        fg: Colors.white,
        accent: c.accent,
        stroke: Colors.white.withValues(alpha: 0.10),
        blur: false,
      );

  IslandAppearance light() => IslandAppearance(
        bg: const Color(0xFFF4F4F6).withValues(alpha: op),
        fg: const Color(0xFF15161A),
        accent: c.accent,
        stroke: Colors.black.withValues(alpha: 0.08),
        blur: false,
      );

  switch (c.style) {
    case IslandStyle.black:
      return dark(const Color(0xFF000000));
    case IslandStyle.white:
      return light();
    case IslandStyle.auto:
      return systemDark ? dark(const Color(0xFF000000)) : light();
    case IslandStyle.glassBlur:
      return IslandAppearance(
        bg: const Color(0xFF2A2C33).withValues(alpha: 0.62 * op),
        fg: Colors.white,
        accent: c.accent,
        stroke: Colors.white.withValues(alpha: 0.22),
        blur: c.blur,
      );
    case IslandStyle.glassClear:
      return IslandAppearance(
        bg: Colors.white.withValues(alpha: 0.14 * op),
        fg: Colors.white,
        accent: c.accent,
        stroke: Colors.white.withValues(alpha: 0.38),
        blur: c.blur,
      );
    case IslandStyle.cover:
      return dark(tintOf(cover ?? const Color(0xFF3A3F4B), 0.22));
    case IslandStyle.gradient:
      return dark(
        tintOf(cover ?? const Color(0xFF5B4B8A), 0.30),
        bg2: const Color(0xFF000000),
      );
  }
}

/// Pengaturan Dynamic Island: satu notifier, tersimpan otomatis.
class IslandSettings {
  IslandSettings._();
  static final IslandSettings instance = IslandSettings._();

  static const _key = 'vynora_island_config_v1';

  final ValueNotifier<IslandConfig> config =
      ValueNotifier<IslandConfig>(const IslandConfig());

  Future<void>? _loading;
  SharedPreferences? _prefs;

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final p = _prefs = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw != null) {
        config.value = IslandConfig.fromJson(
            Map<String, Object?>.from(jsonDecode(raw) as Map));
      }
    } catch (_) {}
    config.addListener(_save);
  }

  Future<void> _save() async {
    try {
      await _prefs?.setString(_key, jsonEncode(config.value.toJson()));
    } catch (_) {}
  }

  void update(IslandConfig Function(IslandConfig c) change) {
    config.value = change(config.value);
  }

  /// Kembalikan semua ke bawaan (Dynamic Island tetap pada status aktif/nonaktif).
  void reset() {
    final on = config.value.enabled;
    config.value = const IslandConfig().copyWith(enabled: on);
  }
}
