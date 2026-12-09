# Vynora: Intro, Dynamic Island, dan 4 Widget

## Isi baru
- Intro: vynora_intro.webm diputar native di atas Flutter saat aplikasi dibuka (ketuk untuk lewati).
- Pengaturan native "Dynamic Island & Widget" (tanpa perlu ubah Dart): tekan lama ikon aplikasi, atau lewat kartu pengantar yang muncul sekali setelah intro.
- Widget: Pemutar (3 ukuran otomatis), Sampul, Streak, Hari Ini.
- Streak dan Hari Ini dihitung dari lagu yang diputar (MediaSession yang sama), disimpan hanya di perangkat.

## Pasang (Termux)
    rm -rf ~/tmp-island && mkdir ~/tmp-island
    unzip -o ~/storage/downloads/Vynora-widget-island.zip -d ~/tmp-island
    cp -a ~/tmp-island/HokTifyy-main/. ~/hoktifyy/
    rm -rf ~/tmp-island
    cd ~/hoktifyy && git add -A && git commit -m "Intro, Island, widget baru" && git push
    gh workflow run build-apk.yml && sleep 5 && gh run watch

## Uji
1. Buka aplikasi: intro tampil, lalu kartu pengantar (sekali).
2. Tekan Atur sekarang: nyalakan Dynamic Island, beri izin, Tes tampilan.
3. Tekan lama ikon aplikasi: ada "Island & Widget".
4. Pasang keempat widget, putar lagu 1 menit, cek Streak dan Hari Ini.

## Pembaruan: splash, ikon iPhone, kaca natural
- Splash sistem Android: kotak putih berisi ikon lama dihapus. Tema `VynoraLaunchTheme` (hitam polos, ikon splash transparan) dipasang di AndroidManifest, jadi layar langsung hitam lalu intro Vynora.
- Ikon gaya iPhone (28 ikon): `assets/icons/ios/*.svg` (sumber), `res/drawable/ic_vy_*.xml` (native), dan `lib/ui/vy_icons.dart` (Flutter, tanpa paket tambahan): `VyIcon('home', size: 24, color: Colors.white)`.
- Kaca lebih natural: rim putih halus (terang kiri atas, redup tengah), tanpa border pelangi, di widget, Island, kartu pengantar, dan menu native. Untuk Flutter: `VyGlass(child: ...)` di `lib/ui/vy_glass.dart`.
- `VynoraIslandTile()` siap dipasang di halaman Pengaturan Flutter untuk membuka pengaturan Island & Widget.
- `lib/ui/vy_player.dart`: `VyPlayerScreen` (pemutar penuh: sampul blur, seekbar, kontrol kaca). Widget mandiri, sambungkan ke handler audio_service lewat callback.
