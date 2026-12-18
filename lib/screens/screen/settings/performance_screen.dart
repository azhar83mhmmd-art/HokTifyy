import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:streambeats/core/island/island_bridge.dart';
import 'package:streambeats/core/performance/performance_settings.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/core/widgets/vynora_ui.dart';

/// Halaman Pengaturan > Personalisasi > Performa.
///
/// Buka dengan `PerformaScreen.open(context)`.
class PerformaScreen extends StatefulWidget {
  const PerformaScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const PerformaScreen()));

  @override
  State<PerformaScreen> createState() => _PerformaScreenState();
}

class _PerformaScreenState extends State<PerformaScreen> {
  final ps = PerformanceSettings.instance;
  ({double current, double max})? _refresh;

  @override
  void initState() {
    super.initState();
    IslandBridge.instance.refreshInfo().then((r) {
      if (mounted) setState(() => _refresh = r);
    });
    ps.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  String _modeName(PerfMode m) => switch (m) {
        PerfMode.auto => 'Otomatis',
        PerfMode.balanced => 'Seimbang',
        PerfMode.max => 'Maksimal',
        PerfMode.saver => 'Hemat daya',
        PerfMode.custom => 'Kustom',
      };

  String _modeValue() => ps.mode.value == PerfMode.auto
      ? 'Otomatis · ${_modeName(ps.autoResolved.value)}'
      : _modeName(ps.mode.value);

  String _modeDesc(PerfMode m) => switch (m) {
        PerfMode.auto =>
          'Mengikuti hasil Tes ponsel (saat ini: ${_modeName(ps.autoResolved.value)}).',
        PerfMode.balanced =>
          'Efek utama tetap aktif. Lensa kaca dan refresh rate tinggi dimatikan agar baterai awet.',
        PerfMode.max => 'Semua efek aktif untuk tampilan terbaik.',
        PerfMode.saver =>
          'Efek berat dimatikan dan sampul memakai gambar ringan. Paling hemat baterai.',
        PerfMode.custom => 'Atur setiap efek sendiri di bagian Rincian.',
      };

  Future<void> _pickMode() async {
    HapticFeedback.selectionClick();
    final picked = await showModalBottomSheet<PerfMode>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppTheme.darkSlate,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Mode performa',
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ),
            for (final m in PerfMode.values)
              ListTile(
                title: Text(_modeName(m),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                subtitle: Text(_modeDesc(m),
                    style: const TextStyle(
                        fontSize: 13, color: AppTheme.mutedGray)),
                trailing: ps.mode.value == m
                    ? const Icon(CupertinoIcons.checkmark_alt,
                        color: AppTheme.vynoraAccent)
                    : null,
                onTap: () => Navigator.pop(ctx, m),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) ps.setMode(picked);
  }

  Future<T?> _pickOption<T>({
    required String title,
    required T current,
    required List<(T, String, String)> options,
  }) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppTheme.darkSlate,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ),
            for (final o in options)
              ListTile(
                title: Text(o.$2,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                subtitle: Text(o.$3,
                    style: const TextStyle(
                        fontSize: 13, color: AppTheme.mutedGray)),
                trailing: o.$1 == current
                    ? const Icon(CupertinoIcons.checkmark_alt,
                        color: AppTheme.vynoraAccent)
                    : null,
                onTap: () => Navigator.pop(ctx, o.$1),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _runTest() async {
    HapticFeedback.mediumImpact();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(canPop: false, child: _TestDialog()),
    );
    final r = await ps.runDeviceTest();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    final msg = r.level == null
        ? 'Data belum cukup untuk menyimpulkan. Coba lagi.'
        : 'Hasil: ${_modeName(r.level!)} · frame terlambat 10% teratas '
            '${r.p90Ms.toStringAsFixed(1).replaceAll('.', ',')} md';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  String _refreshDesc() {
    final r = _refresh;
    if (r == null) {
      return 'Izinkan layar 90/120 Hz bila perangkat mendukung. Mati: dibatasi sekitar 60 Hz.';
    }
    if (r.max <= 61) {
      return 'Layar ini hanya mendukung 60 Hz, jadi pengaturan ini tidak berpengaruh.';
    }
    return 'Layar ini mendukung hingga ${r.max.round()} Hz. Mati: dibatasi sekitar 60 Hz.';
  }

  void _needCustom() {
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Pilih mode Kustom untuk mengubah efek satu per satu.')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ps.any,
      builder: (context, _) {
        final editable = ps.mode.value == PerfMode.custom;
        return DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF0F1114),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: [Color(0xFF14313A), Color(0xFF0F1114)],
            ),
          ),
          child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            centerTitle: true,
            backgroundColor: Colors.transparent,
            scrolledUnderElevation: 0,
            toolbarHeight: 72,
            title: const Text('Performa',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            leadingWidth: 72,
            leading: const VynoraBackButton(),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
            children: [
              _IndicatorCard(ps: ps),
              const _SectionLabel('Mode'),
              _Group(children: [
                _SettingRow(
                  icon: CupertinoIcons.slider_horizontal_3,
                  title: 'Mode performa',
                  subtitle: '',
                  trailing: _ValueChip(_modeValue()),
                  onTap: _pickMode,
                ),
                _SettingRow(
                  icon: CupertinoIcons.speedometer,
                  title: 'Tes ponsel',
                  subtitle: 'Uji kelancaran selama 3 detik',
                  trailing: const Icon(CupertinoIcons.chevron_forward,
                      color: AppTheme.mutedGray),
                  onTap: _runTest,
                ),
              ]),
              const _SectionLabel('Rincian'),
              _Group(children: [
                _toggle(CupertinoIcons.drop, 'Kaca buram',
                    'Latar buram pada kartu dan panel. Mematikannya menghemat GPU.',
                    ps.blurGlass, editable),
                _toggle(CupertinoIcons.circle_lefthalf_fill, 'Lensa kaca',
                    'Kilau lembut di sudut kartu kaca.', ps.glassLens, editable),
                _toggle(CupertinoIcons.text_bubble, 'Blur baris lirik',
                    'Baris lirik yang belum atau sudah lewat dikaburkan.',
                    ps.lyricBlur, editable),
                _toggle(CupertinoIcons.play_circle, 'Sampul bergerak',
                    'Sampul mengecil saat dijeda dan bercahaya saat diputar.',
                    ps.movingCover, editable),
                _toggle(CupertinoIcons.sparkles, 'Animasi halus',
                    'Transisi dan animasi dekoratif seperti waveform.',
                    ps.smoothAnim, editable),
                _toggle(CupertinoIcons.bolt, 'Refresh rate tinggi',
                    _refreshDesc(), ps.highRefresh, editable),
                _SettingRow(
                  icon: CupertinoIcons.photo,
                  title: 'Kualitas gambar',
                  subtitle: '',
                  trailing: _ValueChip(
                      ps.imageQuality.value == CoverImageQuality.saver
                          ? 'Hemat'
                          : 'Normal',
                      muted: !editable),
                  enabled: editable,
                  onTap: editable
                      ? () async {
                          final v = await _pickOption<CoverImageQuality>(
                            title: 'Kualitas gambar',
                            current: ps.imageQuality.value,
                            options: const [
                              (
                                CoverImageQuality.saver,
                                'Hemat',
                                'Sampul resolusi rendah, hemat data dan memori.'
                              ),
                              (
                                CoverImageQuality.normal,
                                'Normal',
                                'Sampul resolusi tinggi.'
                              ),
                            ],
                          );
                          if (v != null) ps.imageQuality.value = v;
                        }
                      : _needCustom,
                ),
                _toggle(CupertinoIcons.cloud_download, 'Muat layar lebih awal',
                    'Pemutar dan lirik terbuka lebih cepat.',
                    ps.preloadScreens, editable),
                _SettingRow(
                  icon: CupertinoIcons.videocam,
                  title: 'Kualitas video yang dibagikan',
                  subtitle: '',
                  trailing: _ValueChip('${ps.sharedVideoHeight.value}p',
                      muted: !editable),
                  enabled: editable,
                  onTap: editable
                      ? () async {
                          final v = await _pickOption<int>(
                            title: 'Kualitas video yang dibagikan',
                            current: ps.sharedVideoHeight.value,
                            options: const [
                              (720, '720p', 'Berkas lebih kecil, proses lebih cepat.'),
                              (1080, '1080p', 'Lebih tajam, proses lebih lama.'),
                            ],
                          );
                          if (v != null) ps.sharedVideoHeight.value = v;
                        }
                      : _needCustom,
                ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                child: Text(
                  editable
                      ? 'Mode Kustom aktif. Ubah efek sesuai kebutuhanmu.'
                      : 'Ubah lewat Kustom.',
                  style: const TextStyle(
                      fontSize: 13, color: AppTheme.mutedGray),
                ),
              ),
            ],
          ),
        ),
        );
      },
    );
  }

  Widget _toggle(IconData icon, String title, String subtitle,
      ValueNotifier<bool> n, bool editable) {
    return _SettingRow(
      icon: icon,
      title: title,
      subtitle: title == 'Muat layar lebih awal' ? subtitle : '',
      enabled: editable,
      trailing: IgnorePointer(
        ignoring: !editable,
        child: Opacity(
          opacity: editable ? 1 : 0.55,
          child: VynoraToggle(value: n.value, onChanged: (v) => n.value = v),
        ),
      ),
      onTap: editable ? () {
        HapticFeedback.selectionClick();
        n.value = !n.value;
      } : _needCustom,
    );
  }
}

// ---------------------------------------------------------------------------

class _IndicatorCard extends StatelessWidget {
  const _IndicatorCard({required this.ps});
  final PerformanceSettings ps;

  static const _icons = <IconData>[
    CupertinoIcons.drop,
    CupertinoIcons.circle_lefthalf_fill,
    CupertinoIcons.text_bubble,
    CupertinoIcons.play_circle,
    CupertinoIcons.sparkles,
    CupertinoIcons.bolt,
    CupertinoIcons.photo,
    CupertinoIcons.cloud_download,
    CupertinoIcons.videocam,
  ];

  @override
  Widget build(BuildContext context) {
    final flags = ps.activeFlags;
    return VynoraGlassCard(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < flags.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i == flags.length - 1 ? 0 : 6),
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          height: flags[i] ? 64 : 38,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: flags[i]
                                ? const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF4A5060),
                                      Color(0xFF8B92A0)
                                    ],
                                  )
                                : null,
                            color:
                                flags[i] ? null : Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Icon(_icons[i],
                            size: 20,
                            color: flags[i]
                                ? AppTheme.softWhite
                                : AppTheme.mutedGray.withValues(alpha: 0.6)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text('${ps.activeCount} dari ${PerformanceSettings.effectCount} efek aktif',
              style: const TextStyle(fontSize: 14, color: AppTheme.mutedGray)),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 26, 8, 10),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.mutedGray,
                letterSpacing: 0.3)),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF1A1D20),
          borderRadius: BorderRadius.circular(24),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(
                      height: 1,
                      thickness: 1,
                      indent: 68,
                      color: Colors.white.withValues(alpha: 0.06)),
                children[i],
              ],
            ],
          ),
        ),
      );
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Opacity(
          opacity: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                VynoraIconTile(icon: icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 16.5, fontWeight: FontWeight.w500)),
                      if (subtitle.isNotEmpty) Text(subtitle,
                          style: const TextStyle(
                              fontSize: 13,
                              height: 1.3,
                              color: AppTheme.mutedGray)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                trailing,
              ],
            ),
          ),
        ),
      );
}

class _ValueChip extends StatelessWidget {
  const _ValueChip(this.text, {this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(fontSize: 16, color: AppTheme.mutedGray));
}

class _TestDialog extends StatelessWidget {
  const _TestDialog();

  @override
  Widget build(BuildContext context) => const Dialog(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(strokeWidth: 4),
              ),
              SizedBox(height: 20),
              Text('Menguji kelancaran…',
                  style:
                      TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              Text('Biarkan layar menyala, sekitar 3 detik.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppTheme.mutedGray)),
            ],
          ),
        ),
      );
}
