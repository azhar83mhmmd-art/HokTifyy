# Vynora v13 — Tahap 4

## Dependensi (pubspec.yaml)
  shared_preferences: ^2.3.0   # bila belum ada

## Pasang Dynamic Island (Android) — lihat android/PASANG-DYNAMIC-ISLAND.md
  1. salin android/app/src/main/kotlin/com/vynora/island/
  2. izin SYSTEM_ALERT_WINDOW di AndroidManifest.xml
  3. flutterEngine.plugins.add(com.vynora.island.VynoraIslandPlugin()) di MainActivity

## File baru
  lib/core/island/island_settings.dart        model, preset (Malam/Siang/Embun/Kristal/Senja), simpan otomatis
  lib/core/island/island_bridge.dart          jembatan ke Android + sinkron lagu (IslandController.attach)
  lib/screens/screen/settings/dynamic_island_screen.dart   DynamicIslandScreen.open(context)
  lib/screens/screen/settings/vynora_settings_screen.dart  Pengaturan utama (callback opsional)
  lib/screens/widgets/vynora_queue_sheet.dart  VynoraQueueSheet.show(context, ...)
  lib/screens/widgets/vynora_mini_player.dart  VynoraMiniPlayer(onOpen: ...)

## Cara menyambungkan
  Pengaturan : Navigator.push(... VynoraSettingsScreen(profileName:..., onBackup:..., sources:[...]))
  Antrean    : VynoraQueueSheet.show(context, sourceLabel: 'Radio Sial', onClear:..., onReorder:..., onRemove:...)
               (tombol Kosongkan / Ubah muncul hanya bila callback diberikan)
  Mini player: letakkan di Stack kerangka aplikasi di atas navigasi bawah

## Tidak ditambahkan
  Mode Video: engine tidak punya sumber video (sesuai permintaan, tidak dipasang).
  Kelola/urutkan widget: urutan widget diatur peluncur Android, bukan aplikasi.
