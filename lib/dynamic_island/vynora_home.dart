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
    this.style = 0,
  });

  final bool supported;
  final bool hasPermission;
  final bool enabled;
  final bool running;
  final int offsetDp;
  final bool canPinWidget;
  final int widgetCount;

  /// Gaya island: 0 = hitam, 1 = kaca bening, 2 = warna lagu.
  final int style;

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
      style: ((m['style'] as num?)?.toInt() ?? VynoraHome._localStyle).clamp(0, 2).toInt(),
    );
  }

  HomeStatus copyWith({int? style}) => HomeStatus(
        supported: supported,
        hasPermission: hasPermission,
        enabled: enabled,
        running: running,
        offsetDp: offsetDp,
        canPinWidget: canPinWidget,
        widgetCount: widgetCount,
        style: style ?? this.style,
      );

  /// Island benar-benar aktif: dinyalakan pengguna dan izin overlay sudah ada.
  bool get active => enabled && hasPermission;
}

/// Pembungkus MethodChannel `vynora/home`. Tidak membuat audio player:
/// kontrol musik tetap lewat MediaSession audio_service yang sudah ada.
class VynoraHome {
  VynoraHome._();

  static const MethodChannel _channel = MethodChannel('vynora/home');

  /// Gaya terakhir yang dipilih. Dipakai bila sisi Android belum melaporkan
  /// atau belum mendukung gaya, supaya pilihan di kartu tidak mental balik.
  static int _localStyle = 0;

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

  /// Mengganti gaya island (0 hitam, 1 kaca bening, 2 warna lagu).
  /// Mengembalikan status terbaru; gaya tetap tersimpan di sisi Dart
  /// walaupun Android belum menangani metode `setStyle`.
  static Future<HomeStatus> setStyle(int style) async {
    final v = style.clamp(0, 2).toInt();
    _localStyle = v;
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>(
        'setStyle',
        <String, dynamic>{'style': v},
      );
      if (m != null) return HomeStatus.fromMap(m).copyWith(style: v);
    } on PlatformException {
      // jatuh ke status biasa di bawah
    } on MissingPluginException {
      // Android belum punya setStyle
    }
    return (await status()).copyWith(style: v);
  }

  /// Membuka layar izin "Tampil di atas aplikasi lain".
  static Future<void> requestPermission() => _invoke('requestPermission');

  static Future<void> openAppSettings() => _invoke('openAppSettings');

  /// Membuka layar pengaturan native Dynamic Island & Widget (galeri widget, posisi, target).
  static Future<void> openSettings() => _invoke('openSettings');

  static Future<void> setOffset(int offsetDp) =>
      _invoke('setOffset', <String, dynamic>{'offsetDp': offsetDp});

  /// Menampilkan island beberapa detik (lagu saat ini, atau contoh bila tidak ada).
  static Future<bool> preview() async => (await _invoke('preview')) == true;

  /// Meminta Android memasang widget (menampilkan dialog dengan preview widget).
  static Future<bool> pinWidget() async => (await _invoke('pinWidget')) == true;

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
