import 'package:streambeats/screens/screen/settings/lyrics_settings_screen.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:streambeats/screens/screen/wrapped/wrapped_screen.dart';
import 'package:streambeats/routes/app_router.dart';
import 'package:streambeats/screens/screen/settings/performance_screen.dart';
import 'package:streambeats/screens/screen/settings/download_screen.dart';
import 'package:streambeats/screens/screen/settings/dynamic_island_screen.dart';
import 'package:streambeats/screens/screen/ambient/ambient_settings_screen.dart';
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

/// Rute halus: tetap gerak ala iOS (termasuk geser untuk kembali), tapi latar halaman
/// opak agar halaman di bawahnya tidak tembus pandang saat berpindah.
class _SettingsRoute<T> extends CupertinoPageRoute<T> {
  _SettingsRoute({required WidgetBuilder builder}) : super(builder: builder);

  @override
  Duration get transitionDuration => const Duration(milliseconds: 360);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);
}

void _push(BuildContext context, Widget screen) {
  Navigator.push(
    context,
    _SettingsRoute(
      builder: (_) => RepaintBoundary(
        child: ColoredBox(color: const Color(0xFF0E1013), child: screen),
      ),
    ),
  );
}

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) => _GroupPage(
        title: AppLocalizations.of(context)!.settingsTitle,
        children: [
_ProfileSection(),
const SizedBox(height: 16),
_SettingsSection(children: [
_SettingsTile(title: 'Statistik dan Peringkat', subtitle: '', icon: CupertinoIcons.chart_bar_fill, iconColor: Colors.white, onTap: () => context.pushNamed(RoutePaths.statsScreen)),
_SettingsTile(title: 'Pemutaran', subtitle: '', icon: CupertinoIcons.play_fill, iconColor: Colors.white, onTap: () => _push(context, const PlayerSettings())),
_SettingsTile(title: 'Lirik', subtitle: '', icon: CupertinoIcons.text_bubble, iconColor: Colors.white, onTap: () => _push(context, const LyricsSettingsScreen())),
_SettingsTile(title: 'Unduhan', subtitle: '', icon: CupertinoIcons.cloud_download, iconColor: Colors.white, onTap: () => _push(context, const DownloadSettings())),
_SettingsTile(title: 'Musik lokal', subtitle: '', icon: CupertinoIcons.music_albums, iconColor: Colors.white, onTap: () => _push(context, const LocalMusicSettings())),
]),
_SettingsSection(children: [
_SettingsTile(title: 'Tampilan', subtitle: '', icon: MingCute.palette_line, iconColor: Colors.white, onTap: () => _push(context, const AppUISettings())),
_SettingsTile(title: 'Dynamic Island dan widget', subtitle: '', icon: CupertinoIcons.device_phone_portrait, iconColor: Colors.white, onTap: () => _push(context, const DynamicIslandScreen())),
_SettingsTile(title: 'Ambient dan Layar Malam', subtitle: '', icon: CupertinoIcons.moon_stars, iconColor: Colors.white, onTap: () => _push(context, const AmbientSettingsScreen())),
_SettingsTile(title: 'Performa', subtitle: '', icon: CupertinoIcons.speedometer, iconColor: Colors.white, onTap: () => PerformaScreen.open(context)),
]),
_SettingsSection(children: [
_SettingsTile(title: 'Umum', subtitle: '', icon: CupertinoIcons.gear, iconColor: Colors.white, onTap: () => _push(context, _GroupPage(title: 'Umum', children: [_SettingsSection(children: [
if (AppIconService.supported)
_SettingsTile(title: 'Ikon aplikasi', subtitle: '', icon: CupertinoIcons.square_grid_3x2, iconColor: Colors.white, onTap: () async {
  final cur = await AppIconService.current();
  if (!context.mounted) return;
  await showAppIconPicker(context, cur);
}),
_SettingsTile(title: 'Negara', subtitle: '', icon: CupertinoIcons.globe, iconColor: Colors.white, onTap: () => _push(context, const CountrySettings())),
_SettingsTile(title: 'Plugin', subtitle: '', icon: CupertinoIcons.cube_box, iconColor: Colors.white, onTap: () => _push(context, const PluginManagerScreen())),
_SettingsTile(title: 'Default plugin', subtitle: '', icon: CupertinoIcons.gear, iconColor: Colors.white, onTap: () => _push(context, const PluginDefaultsSettings())),
_SettingsTile(title: 'Last.fm', subtitle: '', icon: CupertinoIcons.antenna_radiowaves_left_right, iconColor: Colors.white, onTap: () => _push(context, const LastDotFM())),
_SettingsTile(title: 'Pembaruan', subtitle: '', icon: CupertinoIcons.arrow_down_circle, iconColor: Colors.white, onTap: () => _push(context, const UpdatesSettings())),
_SettingsTile(title: 'Unduh APK', subtitle: '', icon: CupertinoIcons.cloud_download, iconColor: Colors.white, onTap: () => DownloadApkScreen.open(context)),
]),]))),
_SettingsTile(title: 'Data', subtitle: '', icon: CupertinoIcons.tray_full, iconColor: Colors.white, onTap: () => _push(context, _GroupPage(title: 'Data', children: [_SettingsSection(children: [
_SettingsTile(title: 'Penyimpanan', subtitle: '', icon: CupertinoIcons.tray_full, iconColor: Colors.white, onTap: () => _push(context, const BackupSettings())),
_SettingsTile(title: 'Vynora Wrapped', subtitle: '', icon: CupertinoIcons.sparkles, iconColor: Colors.white, onTap: () => _push(context, const WrappedScreen(identity: false))),
_SettingsTile(title: 'Vynora Identity', subtitle: '', icon: CupertinoIcons.person_crop_rectangle, iconColor: Colors.white, onTap: () => _push(context, const WrappedScreen(identity: true))),
]),]))),
]),
_SettingsSection(children: [
_SettingsTile(title: 'Info Vynora', subtitle: '', icon: CupertinoIcons.info_circle, iconColor: Colors.white, onTap: () => _push(context, const About())),
]),
        ],
      );
}

/// Halaman bergaya iPhone: judul di tengah, tombol kembali kaca, grup membulat.
class _GroupPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _GroupPage({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final bottom = MediaQuery.of(context).padding.bottom + (canPop ? 100 : 168);
    return Scaffold(
      backgroundColor: const Color(0xFF0E1013),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [Color(0xFF231B45), Color(0xFF0E1013)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  SizedBox(
                    height: 72,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 68),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(title,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                        if (canPop)
                          Positioned(
                            left: 14,
                            child: IconButton(
                              tooltip: 'Kembali',
                              onPressed: () => Navigator.of(context).maybePop(),
                              style: IconButton.styleFrom(
                                fixedSize: const Size.square(48),
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.07),
                                side: BorderSide(
                                    color:
                                        Colors.white.withValues(alpha: 0.22)),
                              ),
                              icon: const Icon(CupertinoIcons.chevron_back,
                                  color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0x1AFFFFFF)),
                  Expanded(
                    child: ListView(
                      physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics()),
                      padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
                      children: children,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
                color: const Color(0xFF8B9098),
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
              CupertinoIcons.chevron_forward,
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
                title: 'Titik Temu',
                subtitle: 'Dengarkan musik sinkron bersama teman',
                icon: CupertinoIcons.antenna_radiowaves_left_right,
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