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
        centerTitle: true,
        title: const Text('Pengaturan',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        leading: Padding(
          padding: const EdgeInsets.all(6),
          child: IconButton.filledTonal(
            style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.10)),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            onPressed: () => Navigator.maybePop(context),
          ),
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
              padding: EdgeInsets.fromLTRB(8, 26, 8, 10),
              child: Text('Asal musik',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.mutedGray)),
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
                      decoration: const BoxDecoration(gradient: AppTheme.vynoraGradient),
                      child: Center(
                        child: Text(
                          (profileName ?? '?').characters.first.toUpperCase(),
                          style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: Colors.black87),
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

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.deepCharcoal.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(height: 1, indent: 72, color: Colors.white.withValues(alpha: 0.06)),
              children[i],
            ],
          ]),
        ),
      );
}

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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            VynoraIconTile(icon: icon, size: 42),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle!,
                      style: const TextStyle(
                          fontSize: 13, height: 1.3, color: AppTheme.mutedGray)),
                ],
              ]),
            ),
            const SizedBox(width: 10),
            trailing,
          ]),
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
        const Icon(Icons.chevron_right_rounded, color: AppTheme.mutedGray),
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
