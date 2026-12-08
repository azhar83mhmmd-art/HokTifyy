import 'dart:io';
import 'package:flutter/services.dart';

/// Ganti ikon peluncur lewat activity-alias Android.
class AppIconService {
  static const _ch = MethodChannel('vynora/app_icon');
  static const names = <String>['Default', 'Shadow', 'Crystal', 'Galaxy', 'Ocean', 'Forest', 'Sunset', 'Dusk', 'Dream', 'Lavender', 'Cyber', 'Pulse', 'Vortex', 'Crimson', 'Mint', 'Sand', 'Steel', 'Ice', 'Rose', 'Night', 'Aurora', 'Neon Glow', 'Chrome', 'Blaze', 'Pixel'];

  static bool get supported => Platform.isAndroid;

  static Future<int> current() async {
    if (!supported) return 1;
    try {
      return (await _ch.invokeMethod<int>('get')) ?? 1;
    } catch (_) {
      return 1;
    }
  }

  static Future<bool> set(int index) async {
    if (!supported) return false;
    try {
      return (await _ch.invokeMethod<bool>('set', {'index': index})) ?? false;
    } catch (_) {
      return false;
    }
  }
}
