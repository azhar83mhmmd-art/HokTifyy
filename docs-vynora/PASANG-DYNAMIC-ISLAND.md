# Memasang Dynamic Island (Android)

1. Salin folder `android/app/src/main/kotlin/com/vynora/island/` ke proyek.

2. AndroidManifest.xml (di dalam <manifest>, di atas <application>):
     <uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW"/>

3. MainActivity.kt: tambahkan satu baris di configureFlutterEngine
   (setelah super.configureFlutterEngine(flutterEngine)):
     flutterEngine.plugins.add(com.vynora.island.VynoraIslandPlugin())

   Jika MainActivity belum meng-override configureFlutterEngine:
     override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
         super.configureFlutterEngine(flutterEngine)
         flutterEngine.plugins.add(com.vynora.island.VynoraIslandPlugin())
     }

4. Pastikan `import io.flutter.embedding.engine.FlutterEngine` ada di MainActivity.kt.

Cara kerja: kapsul tampil di atas aplikasi lain HANYA saat Vynora tidak sedang
dibuka (di dalam aplikasi, pratinjau di halaman pengaturan yang tampil).
Proses tetap hidup karena layanan pemutaran audio sudah berjalan di latar.
