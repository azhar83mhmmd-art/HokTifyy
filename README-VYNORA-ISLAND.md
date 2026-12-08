# Vynora: Widget Layar Utama + Dynamic Island

## Cara pasang
1. Salin isi zip ini ke proyek (struktur folder sama, timpa file lama):
   - `android/app/src/main/kotlin/com/hoktifyy/app/` : MainActivity.kt, VynoraWidget.kt (diganti), Glass.kt, MediaBridge.kt, IslandView.kt, IslandWidgets.kt, IslandService.kt, IslandChannel.kt (baru)
   - `android/app/src/main/res/` : layout, drawable, xml, values widget (diganti/baru)
   - `android/app/src/main/AndroidManifest.xml` : tambah izin SYSTEM_ALERT_WINDOW dan service IslandService
   - `lib/dynamic_island/` : vynora_home.dart, home_features_card.dart
2. Di halaman Pengaturan, tambahkan satu baris:
   `import 'package:<nama_package>/dynamic_island/home_features_card.dart';` lalu `const HomeFeaturesCard()`.
3. `flutter analyze`, lalu build seperti biasa (workflow GitHub Actions dan signing tidak diubah).

## Arsitektur
Satu `MediaBridge` terhubung ke MediaSession audio_service. Widget dan Island hanya membaca state dan mengirim kontrol lewat sana, jadi tidak ada player kedua.

## Uji (di perangkat)
Putar lagu, lalu: widget ikut berubah; jeda dari widget lalu cek aplikasi; ganti lagu dari Island lalu cek aplikasi; geser progres di Island; ganti lagu dari aplikasi lalu cek Island dan widget; kunci layar; geser Vynora dari recent apps (musik harus tetap jalan).
