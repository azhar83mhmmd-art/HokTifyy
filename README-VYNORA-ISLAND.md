# Vynora v2: Intro, Dynamic Island, Widget

Isi zip ini menimpa zip sebelumnya (struktur folder sama).

## Yang baru
1. **Animasi masuk aplikasi** memakai video `vynora_intro_v2_transparan.webm` (logo kaca + VYNORA MUSIC), diubah jadi `assets/vynora_intro.webp` supaya transparan dan tidak butuh paket tambahan.
2. **Halaman "Dynamic Island & Widget"** baru, bergaya kaca: pratinjau island hidup, izin langkah demi langkah, posisi vertikal + preset, perilaku saat dijeda (8 dtk / 30 dtk / tetap tampil), kartu streak, galeri widget, pilihan warna.
3. **5 widget**: Pemutar (3 ukuran otomatis), Streak, Statistik, Jam + pemutar mini, Sampul. 5 warna kaca (Aurora, Midnight, Ocean, Rose, Mono) berlaku ke semua widget.
4. **Streak** dihitung di perangkat dari lama mendengarkan (1 menit per hari menjaga streak). Tanpa jaringan, tanpa perubahan di pemutar.

## Pasang (Termux, folder proyek ~/hoktifyy)
```
cd ~/hoktifyy
unzip -o ~/storage/downloads/Vynora-widget-island-v2.zip -d /tmp/vy
cp -r /tmp/vy/HokTifyy-main/* .
```

### 1. Intro
`pubspec.yaml`, bagian `flutter:`:
```
  assets:
    - assets/vynora_intro.webp
```
(jika sudah ada `assets:`, cukup tambah satu barisnya). Lalu di `main.dart`, bungkus halaman awal:
```
import 'package:<nama_package>/dynamic_island/vynora_splash.dart';
...
home: VynoraSplash(child: HalamanAwalMu()),
```
Ketuk layar setelah 1,2 detik untuk melewati intro. `VynoraSplash(enabled: false)` mematikannya.
Berkas `res/drawable/launch_background.xml` dibuat hitam agar tidak ada kilatan putih sebelum intro.

### 2. Menu pengaturan (ini yang tadinya tidak muncul)
Kartu lama hanya muncul kalau barisnya ditambahkan sendiri ke halaman Pengaturan. Sekarang bisa otomatis:
```
python3 tools/pasang_pengaturan.py
```
Skrip mencari file Pengaturan, menambah import dan satu baris `VynoraHomeTile()`, dan menyimpan cadangan `.bak`. Kalau ada beberapa kandidat, jalankan ulang dengan path file-nya. Manual: tambahkan `const VynoraHomeTile()` di daftar halaman Pengaturan. `HomeFeaturesCard()` lama tetap jalan dan otomatis memakai tampilan baru.

### 3. Build
`flutter analyze`, lalu build seperti biasa (workflow dan signing tidak diubah).

## Uji di perangkat
- Buka aplikasi: intro tampil ±3,6 detik lalu masuk ke halaman awal.
- Pengaturan > Dynamic Island & Widget: nyalakan, beri izin, geser posisi, tekan "Tes di layar".
- Putar lagu >1 menit lalu buka halaman itu: streak jadi 1 dan batang hari ini muncul.
- Tekan lama layar utama > Widget > Vynora: coba kelima widget, lalu ganti warna kaca dan lihat semua widget ikut berubah.
- Widget Jam/Sampul: tombol putar mengendalikan lagu yang sama dengan aplikasi.

## Arsitektur
Tetap satu `MediaBridge` ke MediaSession audio_service. Widget dan island hanya membaca state. `ListenStats` (WidgetKit.kt) hanya mencatat menit putar per hari di SharedPreferences `vynora_stats`.

## Belum disentuh
Halaman pemutar (Now Playing seperti di screenshot) dan beranda tidak ada di zip ini, jadi tampilannya belum diubah. Kirim file Dart halaman itu untuk didesain ulang.
