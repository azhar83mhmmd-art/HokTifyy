import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/core/widgets/vynora_ui.dart';
import 'package:streambeats/screens/screen/settings/dynamic_island_screen.dart';
import 'package:streambeats/screens/screen/settings/performance_screen.dart';

/// Sumber musik (YouTube Music, Spotify, ...).
class VynoraMusicSource {
  const VynoraMusicSource({
    required this.name,
    required this.description,
    required this.connected,
    required this.onTap,
    required this.connectLabel,
    this.connectedLabel = 'Tersambung',
    required this.logo,
  });

  final String name;
  final String description;
  final bool connected;
  final VoidCallback onTap;
  final String connectLabel;
  final String connectedLabel;
  final Widget logo;
}

/// Pintu masuk Pengaturan. Halaman Dynamic Island dan Performa sudah
/// terpasang. Menu lain diisi lewat callback; menu tanpa callback tidak
/// ditampilkan, jadi tidak ada baris yang tidak berfungsi.
class VynoraSettingsScreen extends StatelessWidget {
  const VynoraSettingsScreen({
    super.key,
    this.profileName,
    this.profileHandle,
    this.profileAvatar,
    this.onProfile,
    this.backupSubtitle,
    this.onBackup,
    this.onRestore,
    this.onPlayback,
    this.onLyrics,
    this.onAppearance,
    this.onGeneral,
    this.onData,
    this.onAbout,
    this.appName = 'Vynora',
    this.appVersion,
    this.sources = const [],
  });

  final String? profileName;
  final String? profileHandle;
  final Widget? profileAvatar;
  final VoidCallback? onProfile;

  final String? backupSubtitle;
  final VoidCallback? onBackup;
  final VoidCallback? onRestore;

  final VoidCallback? onPlayback;
  final VoidCallback? onLyrics;
  final VoidCallback? onAppearance;
  final VoidCallback? onGeneral;
  final VoidCallback? onData;
  final VoidCallback? onAbout;

  final String appName;
  final String? appVersion;
  final List<VynoraMusicSource> sources;

  static Future<void> open(BuildContext context, VynoraSettingsScreen screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final account = <Widget>[
      if (profileName != null) _profile(),
      if (onBackup != null)
        _Row(Icons.cloud_upload_outlined, 'Cadangkan sekarang', backupSubtitle,
            const _Chevron(), onBackup!),
      if (onRestore != null)
        _Row(Icons.restore_rounded, 'Pulihkan dari akun',
            'Kembalikan pustaka dan pengaturan dari cadangan', const _Chevron(), onRestore!),
    ];

    final playback = <Widget>[
      if (onPlayback != null)
        _Row(Icons.play_arrow_rounded, 'Pemutaran',
            'Kualitas audio, putar otomatis, crossfade', const _Chevron(), onPlayback!),
      if (onLyrics != null)
        _Row(Icons.subtitles_outlined, 'Lirik',
            'Sinkronisasi, tampilan, ukuran teks, animasi', const _Chevron(), onLyrics!),
    ];

    final personal = <Widget>[
      if (onAppearance != null)
        _Row(Icons.palette_outlined, 'Tampilan', 'Tema dan warna aplikasi',
            const _Chevron(), onAppearance!),
      _Row(Icons.smartphone_rounded, 'Dynamic Island dan widget',
          'Kapsul lagu di atas aplikasi lain dan widget layar utama',
          const _Chevron(), () => DynamicIslandScreen.open(context)),
      _Row(Icons.speed_rounded, 'Performa',
          'Mode, efek visual, dan tes kelancaran ponsel', const _Chevron(),
          () => PerformaScreen.open(context)),
    ];

    final system = <Widget>[
      if (onGeneral != null)
        _Row(Icons.settings_outlined, 'Umum', 'Bahasa dan perilaku aplikasi',
            const _Chevron(), onGeneral!),
      if (onData != null)
        _Row(Icons.storage_rounded, 'Data', 'Penyimpanan, unduhan, dan cache',
            const _Chevron(), onData!),
      if (onAbout != null)
        _Row(Icons.info_outline_rounded, 'Info $appName', null,
            _Chevron(label: appVersion == null ? null : 'Versi $appVersion'), onAbout!),
    ];

    final groups = <List<Widget>>[account, playback, personal, system]
        .where((g) => g.isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        centerTitle: false,
        toolbarHeight: 64,
        titleSpacing: 0,
        title: const Text('Pengaturan',
            style: TextStyle(fontSize: 20, height: 26 / 20, fontWeight: FontWeight.w700)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
        children: [
          for (var i = 0; i < groups.length; i++) ...[
            if (i > 0) const SizedBox(height: 22),
            _Group(children: groups[i]),
          ],
          if (sources.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Text('Asal musik',
                  style: TextStyle(
                      fontSize: 13, height: 16 / 13, fontWeight: FontWeight.w600, color: AppTheme.primaryColor2)),
            ),
            _Group(children: [for (final s in sources) _SourceRow(s)]),
          ],
        ],
      ),
    );
  }

  Widget _profile() => InkWell(
        onTap: onProfile,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Row(children: [
            SizedBox(
              width: 62,
              height: 62,
              child: ClipOval(
                child: profileAvatar ??
                    DecoratedBox(
                      decoration: const BoxDecoration(color: AppTheme.surfaceHighColor),
                      child: Center(
                        child: Text(
                          (profileName ?? '?').characters.first.toUpperCase(),
                          style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.softWhite),
                        ),
                      ),
                    ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(profileName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                if (profileHandle != null)
                  Text(profileHandle!,
                      style: const TextStyle(fontSize: 15, color: AppTheme.mutedGray)),
              ]),
            ),
            if (onProfile != null) const _Chevron(),
          ]),
        ),
      );
}

/// Kartu grup Auvalys: permukaan S1, sudut 16, garis pemisah tipis 1 dp
/// dengan inset 16 di kiri dan kanan.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Divider(height: 1, thickness: 1, color: AppTheme.outlineColor),
                ),
              children[i],
            ],
          ]),
        ),
      );
}

/// Baris grup Auvalys: tinggi minimal 56, padding 16 x 8, ikon polos 22 dp
/// berwarna tinta + 16, judul 16/600, deskripsi 2 dp di bawahnya.
class _Row extends StatelessWidget {
  const _Row(this.icon, this.title, this.subtitle, this.trailing, this.onTap);
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              Icon(icon, size: 22, color: AppTheme.softWhite),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 16, height: 22 / 16, fontWeight: FontWeight.w600)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!,
                        style: const TextStyle(
                            fontSize: 14,
                            height: 20 / 14,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.primaryColor2)),
                  ],
                ]),
              ),
              const SizedBox(width: 8),
              trailing,
            ]),
          ),
        ),
      );
}

class _Chevron extends StatelessWidget {
  const _Chevron({this.label});
  final String? label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (label != null)
          Text(label!,
              style: const TextStyle(fontSize: 14, color: AppTheme.mutedGray)),
        const Icon(Icons.chevron_right_rounded, size: 20, color: AppTheme.mutedGray),
      ]);
}

class _SourceRow extends StatelessWidget {
  const _SourceRow(this.s);
  final VynoraMusicSource s;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          SizedBox(width: 52, height: 52, child: ClipOval(child: s.logo)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(s.description,
                  style: const TextStyle(fontSize: 14, color: AppTheme.mutedGray)),
            ]),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              s.onTap();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              decoration: BoxDecoration(
                color: s.connected
                    ? Colors.white.withValues(alpha: 0.10)
                    : AppTheme.softWhite,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(
                s.connected ? s.connectedLabel : s.connectLabel,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: s.connected ? AppTheme.softWhite : Colors.black,
                ),
              ),
            ),
          ),
        ]),
      );
}
