import 'package:streambeats/screens/screen/wrapped/wrapped_screen.dart';
import 'package:streambeats/routes/app_router.dart';
import 'package:streambeats/screens/screen/settings/performance_screen.dart';
import 'package:streambeats/screens/screen/settings/download_screen.dart';
import 'package:streambeats/dynamic_island/vynora_island_card.dart';
import 'package:streambeats/core/constants/route_paths.dart';
import 'package:go_router/go_router.dart';
import 'package:streambeats/services/supabase_auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:streambeats/screens/widgets/snackbar.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/about.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/appui_setting.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/local_music_setting.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/plugin_defaults_setting.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/storage_setting.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/country_setting.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/download_setting.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/lastfm_setting.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/player_setting.dart';
import 'package:streambeats/screens/screen/home_views/setting_views/updates_setting.dart';
import 'package:streambeats/screens/screen/plugin_manager_screen.dart';
import 'package:flutter/material.dart' hide Icon;
import 'package:streambeats/core/icons/vynora_icon.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/screens/widgets/app_icon_picker.dart';
import 'package:streambeats/services/app_icon_service.dart';
import 'package:streambeats/l10n/app_localizations.dart';
import 'package:iconsx_plus/iconsx_plus.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final isId = Localizations.localeOf(context).languageCode == 'id';
    final canPop = Navigator.of(context).canPop();
    final media = MediaQuery.of(context);
    // Sebagai tab, konten meluncur di belakang MorphBar: beri ruang bawah.
    final bottomSpace = media.padding.bottom + (canPop ? 32 : 168);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [Color(0xFF1E2A44), Color(0xFF0E1013)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics()),
                padding: EdgeInsets.fromLTRB(16, 8, 16, bottomSpace),
                children: [
                  SizedBox(
                    height: 76,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          AppLocalizations.of(context)!.settingsTitle,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700),
                        ),
                        if (canPop)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              tooltip: isId ? 'Kembali' : 'Back',
                              onPressed: () => Navigator.of(context).maybePop(),
                              style: IconButton.styleFrom(
                                fixedSize: const Size.square(48),
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.07),
                                side: BorderSide(
                                    color:
                                        Colors.white.withValues(alpha: 0.22)),
                              ),
                              icon: const Icon(Icons.arrow_back_rounded,
                                  color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _ProfileSection(),
                  const SizedBox(height: 16),
                  const VynoraIslandCard(),
                  const SizedBox(height: 16),
                  if (AppIconService.supported)
                    _SettingsSection(
                      children: [
                        _SettingsTile(
                          title: 'Ikon aplikasi',
                          subtitle: 'Pilih dari 25 gaya ikon',
                          icon: MingCute.palette_line,
                          iconColor: Default_Theme.accentColor2,
                          isHighlightIcon: true,
                          onTap: () async {
                            final cur = await AppIconService.current();
                            if (!context.mounted) return;
                            await showAppIconPicker(context, cur);
                          },
                        ),
                      ],
                    ),
                  _SettingsSection(
                    children: [
                      _SettingsTile(
                        title: 'Vynora Wrapped',
                        subtitle: 'Rekap musik, video, dan gambar',
                        icon: MingCute.chart_bar_fill,
                        iconColor: Default_Theme.accentColor2,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const WrappedScreen(identity: false))),
                      ),
                      _SettingsTile(
                        title: 'Vynora Identity',
                        subtitle: 'Kartu gaya dengarmu',
                        icon: MingCute.chart_bar_fill,
                        iconColor: Default_Theme.accentColor2,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const WrappedScreen(identity: true))),
                      ),
                    ],
                  ),
                  _SettingsSection(
                    children: [
                      _SettingsTile(
                        title: isId ? 'Statistik dan Peringkat' : 'Stats & Leaderboard',
                        subtitle: isId
                            ? 'Papan peringkat pendengar terbaik'
                            : 'The most dedicated listeners',
                        icon: MingCute.chart_bar_fill,
                        iconColor: Default_Theme.accentColor2,
                        isHighlightIcon: true,
                        onTap: () => context.pushNamed(RoutePaths.statsScreen),
                      ),
                    ],
                  ),

              _SettingsSection(
                children: [
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsPlugins,
                    subtitle:
                        AppLocalizations.of(context)!.settingsPluginsSubtitle,
                    icon: MingCute.plugin_2_fill,
                    iconColor: Default_Theme.accentColor2,
                    isHighlightIcon:
                        true, // Gives the accent color a bit more pop
                    onTap: () =>
                        _navigate(context, const PluginManagerScreen()),
                  ),
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsPluginDefaults,
                    subtitle: AppLocalizations.of(context)!
                        .settingsPluginDefaultsSubtitle,
                    icon: MingCute.settings_6_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () =>
                        _navigate(context, const PluginDefaultsSettings()),
                  ),
                  _SettingsTile(
                    title: 'Performa',
                    subtitle: 'Efek kaca, animasi, dan refresh rate',
                    icon: MingCute.settings_6_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => PerformaScreen.open(context),
                  ),
                  _SettingsTile(
                    title: 'Unduh APK',
                    subtitle: 'Rilis GitHub dan informasi build',
                    icon: MingCute.download_3_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => DownloadApkScreen.open(context),
                  ),
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsUpdates,
                    subtitle:
                        AppLocalizations.of(context)!.settingsUpdatesSubtitle,
                    icon: MingCute.download_3_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const UpdatesSettings()),
                  ),
                ],
              ),

              _SettingsSection(
                children: [
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsPlayer,
                    subtitle:
                        AppLocalizations.of(context)!.settingsPlayerSubtitle,
                    icon: MingCute.airpods_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const PlayerSettings()),
                  ),
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsDownloads,
                    subtitle:
                        AppLocalizations.of(context)!.settingsDownloadsSubtitle,
                    icon: MingCute.folder_download_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const DownloadSettings()),
                  ),
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsLocalTracks,
                    subtitle: AppLocalizations.of(context)!
                        .settingsLocalTracksSubtitle,
                    icon: MingCute.music_2_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const LocalMusicSettings()),
                  ),
                ],
              ),

              _SettingsSection(
                children: [
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsUIElements,
                    subtitle: AppLocalizations.of(context)!
                        .settingsUIElementsSubtitle,
                    icon: MingCute.display_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const AppUISettings()),
                  ),
                  _SettingsTile(
                    title:
                        AppLocalizations.of(context)!.settingsLanguageCountry,
                    subtitle: AppLocalizations.of(context)!
                        .settingsLanguageCountrySubtitle,
                    icon: MingCute.globe_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const CountrySettings()),
                  ),
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsStorage,
                    subtitle:
                        AppLocalizations.of(context)!.settingsStorageSubtitle,
                    icon: MingCute.coin_2_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const BackupSettings()),
                  ),
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsLastFM,
                    subtitle:
                        AppLocalizations.of(context)!.settingsLastFMSubtitle,
                    icon: FontAwesome.lastfm_brand,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const LastDotFM()),
                  ),
                ],
              ),

              _SettingsSection(
                children: [
                  _SettingsTile(
                    title: AppLocalizations.of(context)!.settingsAbout,
                    subtitle:
                        AppLocalizations.of(context)!.settingsAboutSubtitle,
                    icon: MingCute.github_fill,
                    iconColor: Default_Theme.accentColor2,
                    onTap: () => _navigate(context, const About()),
                  ),
                ],
              ),

                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _navigate(BuildContext context, Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final List<Widget> children;
  const _SettingsSection({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1D21),
        borderRadius: BorderRadius.circular(24),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: Colors
              .transparent, // Required to let the InkWell splash render correctly inside
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _buildChildrenWithDividers(),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildChildrenWithDividers() {
    final List<Widget> result = [];
    for (int i = 0; i < children.length; i++) {
      result.add(children[i]);
      if (i < children.length - 1) {
        result.add(
          Divider(
            height: 1,
            color: Default_Theme.primaryColor1
                .withValues(alpha: 0.08),
            indent: 68,
            endIndent: 0,
          ),
        );
      }
    }
    return result;
  }
}

class _SettingsTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final bool isHighlightIcon;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    this.isHighlightIcon = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: Default_Theme.primaryColor1.withValues(alpha: 0.06),
      highlightColor: Default_Theme.primaryColor1.withValues(alpha: 0.04),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF7C8089),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 22, color: Colors.white),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.white54,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: SupabaseAuthService.authStateChanges,
      builder: (context, snapshot) {
        final user = SupabaseAuthService.currentUser;
        if (user != null && !user.isAnonymous) {
          final meta = user.userMetadata ?? {};
          final name = meta['full_name'] ?? user.email ?? 'Vynora User';
          final avatarUrl = meta['avatar_url'];

          return _SettingsSection(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  radius: 24,
                  backgroundColor: Default_Theme.accentColor2.withValues(alpha: 0.2),
                  backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
                  child: avatarUrl == null ? const Icon(Icons.person, color: Default_Theme.accentColor2) : null,
                ),
                title: Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'Tap to sign out',
                  style: TextStyle(
                    color: Default_Theme.primaryColor2.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
                onTap: () async {
                  await SupabaseAuthService.signOut();
                  SnackbarService.showMessage('Signed out successfully.');
                },
              ),
              _SettingsTile(
                title: 'Listen Together (Party Room)',
                subtitle: 'Dengarkan musik sinkron bersama teman',
                icon: Icons.cell_tower_rounded,
                iconColor: Colors.purpleAccent,
                isHighlightIcon: true,
                onTap: () {
                  context.pushNamed('PartyRoom');
                },
              ),
            ],
          );
        } else {
          return _SettingsSection(
            children: [
              _SettingsTile(
                title: 'Sign in with Google',
                subtitle: 'Sign in to share playlists & listen together',
                icon: FontAwesome.google_brand,
                iconColor: Colors.blueAccent,
                isHighlightIcon: true,
                onTap: () async {
                  try {
                    SnackbarService.showMessage('Signing in...');
                    final response = await SupabaseAuthService.signInWithGoogle();
                    if (response != null) {
                      SnackbarService.showMessage('Welcome back!');
                    }
                  } catch (e) {
                    SnackbarService.showMessage('Sign in failed.');
                  }
                },
              ),
            ],
          );
        }
      },
    );
  }
}