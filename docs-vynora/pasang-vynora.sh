#!/data/data/com.termux/files/usr/bin/bash
# Pasang bagian Android/pubspec untuk Vynora v13. Aman dijalankan berulang.
# Jalankan dari root proyek:  bash docs-vynora/pasang-vynora.sh
set -e
cd "$(dirname "$0")/.."

# 1) dependensi
if [ -f pubspec.yaml ]; then
  grep -q '^  shared_preferences:' pubspec.yaml || \
    sed -i '/^dependencies:/a\  shared_preferences: ^2.3.0' pubspec.yaml
  echo "pubspec: shared_preferences OK"
fi

# 2) izin overlay Dynamic Island
MAN=android/app/src/main/AndroidManifest.xml
if [ -f "$MAN" ]; then
  grep -q SYSTEM_ALERT_WINDOW "$MAN" || \
    sed -i '0,/<application/s//<uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW"\/>\n    <application/' "$MAN"
  echo "manifest: SYSTEM_ALERT_WINDOW OK"
fi

# 3) daftarkan plugin di MainActivity.kt
MA=$(find android/app/src/main -name 'MainActivity.kt' | head -1)
if [ -n "$MA" ]; then
  if grep -q VynoraIslandPlugin "$MA"; then
    echo "MainActivity: plugin sudah terdaftar"
  elif grep -q 'super.configureFlutterEngine(flutterEngine)' "$MA"; then
    sed -i 's/\(\s*\)super\.configureFlutterEngine(flutterEngine)/&\n\1flutterEngine.plugins.add(com.vynora.island.VynoraIslandPlugin())/' "$MA"
    echo "MainActivity: plugin didaftarkan"
  else
    echo "!! MainActivity.kt belum punya configureFlutterEngine."
    echo "   Tambahkan manual: lihat docs-vynora/PASANG-DYNAMIC-ISLAND.md"
  fi
fi
