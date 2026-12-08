import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:streambeats/core/constants/route_paths.dart';
import 'package:streambeats/screens/screen/offline_screen.dart';

/// Blok "Koleksi" di Pustaka (gaya Metrolist): pintu masuk ke musik offline
/// dan musik di ponsel. Menggantikan tab Offline yang dulu ada di navbar.
class LibraryCollections extends StatelessWidget {
  const LibraryCollections({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 0, 6),
            child: Text(
              'Koleksi',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: Colors.white,
              ),
            ),
          ),
          _CollectionTile(
            icon: Icons.cloud_download_outlined,
            label: 'Offline',
            hint: 'Lagu yang diunduh',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const OfflineScreen()),
            ),
          ),
          _CollectionTile(
            icon: Icons.phone_android_rounded,
            label: 'Di ponsel',
            hint: 'Musik di penyimpanan perangkat',
            onTap: () => context.goNamed(RoutePaths.localMusicScreen),
          ),
        ],
      ),
    );
  }
}

class _CollectionTile extends StatelessWidget {
  const _CollectionTile({
    required this.icon,
    required this.label,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 28, color: Colors.white),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 28,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}
