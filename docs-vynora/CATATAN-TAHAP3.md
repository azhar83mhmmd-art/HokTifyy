# Vynora v13 — Tahap 3 (Performa)

Dependensi yang dibutuhkan (tambahkan ke pubspec.yaml bila belum ada):
  shared_preferences: ^2.3.0

Cara membuka halaman:
  PerformaScreen.open(context);   // lib/screens/screen/settings/performance_screen.dart

Terhubung nyata (mengubah perilaku aplikasi):
  - Kaca buram, Lensa kaca, Animasi halus -> VynoraGlassCard / VynoraWaveform (core/widgets/vynora_ui.dart)
  - Sampul bergerak, Kualitas gambar, Animasi halus -> sampul di player_screen.dart
  - Kualitas video yang dibagikan -> ekspor video di story_studio.dart (720p/1080p)
  - Tes ponsel -> mengukur waktu frame nyata 3 detik, hasilnya dipakai mode Otomatis

Siap disambungkan (notifier sudah ada, perlu file yang belum dikirim):
  - Blur baris lirik   -> PerformanceSettings.instance.lyricBlur   (fullscreen_lyrics_view.dart)
  - Refresh rate tinggi -> PerformanceSettings.instance.highRefresh (butuh kode native/MainActivity.kt)
  - Muat layar lebih awal -> PerformanceSettings.instance.preloadScreens (kerangka navigasi/shell)
