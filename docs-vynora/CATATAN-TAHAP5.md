# Vynora v13 — Tahap 5

## Refresh rate tinggi — SUDAH BERFUNGSI (tanpa mengubah MainActivity)
  Lewat VynoraIslandPlugin (kini ActivityAware): mengatur preferredDisplayModeId jendela.
  Aktif  -> memilih laju tertinggi pada resolusi layar yang sama (mis. 90/120 Hz)
  Mati   -> membatasi ke mode yang paling mendekati 60 Hz
  Halaman Performa menampilkan laju maksimum layar; di layar 60 Hz keterangan menyatakan
  pengaturan tidak berpengaruh. Memerlukan Android 6 (API 23) ke atas.
  Diterapkan saat aplikasi dibuka (setelah PerformanceSettings.ensureLoaded) dan tiap kali berubah.

## Masih menunggu file (tidak ditebak agar pemutaran tidak rusak)
  - Antrean: Kosongkan / Ubah / seret-urut / hapus  -> up_next_panel.dart (operasi antrean)
  - Blur baris lirik                                -> fullscreen_lyrics_view.dart
  - Muat layar lebih awal                           -> kerangka navigasi (shell) yang membuka pemutar
