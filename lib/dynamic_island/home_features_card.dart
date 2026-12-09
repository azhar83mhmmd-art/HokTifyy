import 'package:flutter/material.dart';

import 'vynora_home.dart';

/// Kartu pengaturan "Widget & Dynamic Island". Taruh di halaman Pengaturan:
///   const HomeFeaturesCard()
class HomeFeaturesCard extends StatefulWidget {
  const HomeFeaturesCard({super.key});

  @override
  State<HomeFeaturesCard> createState() => _HomeFeaturesCardState();
}

class _HomeFeaturesCardState extends State<HomeFeaturesCard>
    with WidgetsBindingObserver {
  HomeStatus _s = HomeStatus.empty;
  bool _loaded = false;
  double _offset = 0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Kembali dari layar izin Android: baca ulang status.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final s = await VynoraHome.status();
    if (!mounted) return;
    setState(() {
      _s = s;
      _loaded = true;
      if (!_dragging) _offset = s.offsetDp.toDouble();
    });
  }

  Future<void> _toggle(bool on) async {
    if (!on) {
      final s = await VynoraHome.setEnabled(false);
      if (mounted) setState(() => _s = s);
      return;
    }
    if (!_s.hasPermission) {
      final ok = await _explainPermission();
      if (ok != true) return;
      await VynoraHome.setEnabled(true);
      await VynoraHome.requestPermission();
      return;
    }
    final s = await VynoraHome.setEnabled(true);
    if (mounted) setState(() => _s = s);
  }

  Future<bool?> _explainPermission() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Izin tampil di atas aplikasi lain'),
        content: const Text(
          'Dynamic Island adalah kapsul kecil yang melayang di atas aplikasi '
          'lain, supaya kamu bisa mengganti lagu tanpa membuka Vynora. '
          'Android mewajibkan izin ini untuk menampilkannya.\n\n'
          'Izin hanya dipakai untuk kapsul musik dan bisa dicabut kapan saja. '
          'Tanpa izin, kontrol musik tetap ada di notifikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Nanti'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
  }

  Future<void> _pin() async {
    final ok = await VynoraHome.pinWidget();
    if (!mounted || ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Tekan lama layar utama, pilih Widget, lalu cari Vynora.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant);

    if (!_loaded) {
      return const SizedBox(
        height: 72,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    String islandHint;
    if (_s.active) {
      islandHint = 'Kapsul musik melayang saat Vynora ada di latar belakang.';
    } else if (_s.enabled && !_s.hasPermission) {
      islandHint = 'Butuh izin tampil di atas aplikasi lain.';
    } else {
      islandHint = 'Kontrol lagu dari kapsul di atas layar, tanpa membuka Vynora.';
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.blur_circular_rounded, color: cs.primary),
                const SizedBox(width: 10),
                Text('Widget & Dynamic Island', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dynamic Island'),
              subtitle: Text(islandHint),
              value: _s.active,
              onChanged: _toggle,
            ),
            if (_s.enabled && !_s.hasPermission)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await _explainPermission();
                    if (ok == true) await VynoraHome.requestPermission();
                  },
                  icon: const Icon(Icons.verified_user_outlined),
                  label: const Text('Beri izin'),
                ),
              ),
            if (_s.active) ...[
              const SizedBox(height: 8),
              Text('Posisi vertikal: ${_offset.round()} dp', style: muted),
              Slider(
                value: _offset.clamp(-8.0, 48.0).toDouble(),
                min: -8,
                max: 48,
                divisions: 56,
                label: '${_offset.round()} dp',
                onChangeStart: (_) => _dragging = true,
                onChanged: (v) => setState(() => _offset = v),
                onChangeEnd: (v) async {
                  _dragging = false;
                  await VynoraHome.setOffset(v.round());
                  await VynoraHome.preview();
                },
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: VynoraHome.preview,
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  label: const Text('Tes tampilan'),
                ),
              ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: VynoraHome.openSettings,
                icon: const Icon(Icons.tune_rounded),
                label: const Text('Pengaturan lengkap & galeri widget'),
              ),
            ),
            const Divider(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.widgets_rounded, color: cs.primary),
              title: const Text('Widget layar utama'),
              subtitle: Text(
                _s.widgetCount > 0
                    ? '${_s.widgetCount} widget terpasang. Ukuran bisa diubah.'
                    : 'Widget musik kaca dengan cover, progres, dan tombol kontrol.',
              ),
              trailing: _s.canPinWidget
                  ? ElevatedButton(onPressed: _pin, child: const Text('Pasang'))
                  : null,
            ),
            if (!_s.canPinWidget)
              Text(
                'Tekan lama layar utama, pilih Widget, lalu cari Vynora.',
                style: muted,
              ),
            const SizedBox(height: 8),
            Text(
              'Island tidak muncul di Xiaomi, Oppo, atau Vivo? Buka info '
              'aplikasi, lalu izinkan "Tampilkan jendela pop-up saat berjalan '
              'di latar belakang" dan mulai otomatis.',
              style: muted,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: VynoraHome.openAppSettings,
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Buka info aplikasi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
