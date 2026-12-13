import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:streambeats/core/config/app_config.dart';
import 'package:url_launcher/url_launcher.dart';

const _repo = AppConfig.githubRepo == ''
    ? 'azhar83mhmmd-art/HokTifyy'
    : AppConfig.githubRepo;
const _releases = 'https://github.com/$_repo/releases';

/// Unduh APK lewat GitHub. Tidak ada unduhan otomatis.
class DownloadApkScreen extends StatelessWidget {
  const DownloadApkScreen({super.key});

  static void open(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const DownloadApkScreen()));

  Future<void> _go(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Tautan tidak bisa dibuka.')));
    }
  }

  Widget _tile(IconData icon, String title, String subtitle,
          [VoidCallback? onTap]) =>
      Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Unduh Vynora')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _tile(Icons.download_rounded, 'Download APK (arm64)',
              'Untuk kebanyakan HP modern',
              () => _go(context,
                  '$_releases/latest/download/Vynora-android-arm64-v8a.apk')),
          _tile(Icons.download_rounded, 'Download APK (universal)',
              'Pilih ini bila ragu',
              () => _go(context,
                  '$_releases/latest/download/Vynora-android-universal.apk')),
          _tile(Icons.history_rounded, 'Lihat GitHub Releases',
              'Semua versi yang tersedia', () => _go(context, _releases)),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (_, snap) => _tile(
                Icons.info_outline_rounded,
                'Informasi Build',
                snap.hasData
                    ? 'Versi ${snap.data!.version}, build ${snap.data!.buildNumber}'
                    : 'Memuat...'),
          ),
        ],
      ),
    );
  }
}
