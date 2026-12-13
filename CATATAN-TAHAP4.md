# Tahap 4
- Panel "Setelah ini" di pemutar (player_screen.dart)
- Refresh rate tinggi tersambung (performance_settings.dart)

pubspec.yaml: flutter_displaymode: ^0.6.0
main.dart (agar berlaku sejak aplikasi dibuka): PerformanceSettings.instance.ensureLoaded();
- Pop-up update otomatis mati (kAutoUpdateCheck di explore_screen.dart)
- Halaman unduh: screens/screen/settings/download_screen.dart -> DownloadApkScreen.open(context)
- Info build: flutter build apk --dart-define=APP_VERSION=... --dart-define=BUILD_DATE=...
