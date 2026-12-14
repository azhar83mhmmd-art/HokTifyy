import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsx_plus/iconsx_plus.dart';
import 'package:streambeats/screens/widgets/snackbar.dart';
import 'package:streambeats/services/supabase_party_service.dart';

const _violet = Color(0xFF7C5CFF);
const _teal = Color(0xFF2DD4BF);

/// Titik Temu (Party Room): dengarkan musik sinkron bersama teman.
/// Hanya tampilan yang diperbarui; semua pemanggilan ke SupabasePartyService tetap sama.
class PartyRoomScreen extends StatefulWidget {
  const PartyRoomScreen({Key? key}) : super(key: key);

  @override
  State<PartyRoomScreen> createState() => _PartyRoomScreenState();
}

class _PartyRoomScreenState extends State<PartyRoomScreen> {
  final _joinController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _joinController.dispose();
    super.dispose();
  }

  void _createParty() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      SnackbarService.showMessage('Membuat ruang party...');
      final code = await SupabasePartyService.createParty();
      if (code != null) {
        SnackbarService.showMessage('Ruang dibuat! Kode: $code');
      } else {
        _error = 'Gagal membuat ruang. Coba lagi.';
        SnackbarService.showMessage('Gagal membuat ruang.');
      }
    } catch (e) {
      _error = 'Gagal membuat ruang: ${e.toString().replaceAll('Exception: ', '')}';
    }
    if (mounted) setState(() => _busy = false);
  }

  void _joinParty() async {
    if (_busy) return;
    final code = _joinController.text.trim().toUpperCase();
    if (code.length < 5) {
      setState(() => _error = 'Kode ruang terdiri dari 5 sampai 6 karakter.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      SnackbarService.showMessage('Bergabung ke $code...');
      final success = await SupabasePartyService.joinParty(code);
      if (success) {
        SnackbarService.showMessage('Berhasil bergabung!');
      } else {
        _error = 'Gagal bergabung. Periksa kodenya.';
        SnackbarService.showMessage('Gagal bergabung.');
      }
    } catch (e) {
      _error = 'Gagal bergabung: ${e.toString().replaceAll('Exception: ', '')}';
      SnackbarService.showMessage(_error!);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _leaveParty() async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1D21),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Keluar dari ruang?',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        content: Text('Pemutaran kamu tidak lagi disinkronkan.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Keluar',
                  style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SupabasePartyService.leaveParty();
      SnackbarService.showMessage('Meninggalkan party.');
    } catch (e) {
      _error = 'Gagal meninggalkan party: $e';
      SnackbarService.showMessage(_error!);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.selectionClick();
    SnackbarService.showMessage('Kode $code disalin');
  }

  @override
  Widget build(BuildContext context) {
    final inParty = SupabasePartyService.currentRole != PartyRole.none;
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
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  _topBar(),
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        switchInCurve: Curves.easeOutCubic,
                        child: KeyedSubtree(
                          key: ValueKey(inParty),
                          child: inParty
                              ? _buildInPartyView()
                              : _buildJoinCreateView(),
                        ),
                      ),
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

  Widget _topBar() => SizedBox(
        height: 64,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Text('Titik Temu',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
            Positioned(
              left: 14,
              child: IconButton(
                tooltip: 'Kembali',
                onPressed: () => context.pop(),
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(46),
                  backgroundColor: Colors.white.withValues(alpha: 0.07),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
                ),
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      );

  BoxDecoration _glass({double radius = 28}) => BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.11),
            Colors.white.withValues(alpha: 0.04),
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      );

  Widget _orb(IconData icon, {Color a = _violet, Color b = _teal}) => Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [a, b]),
          boxShadow: [
            BoxShadow(
                color: a.withValues(alpha: 0.45),
                blurRadius: 30,
                offset: const Offset(0, 10)),
          ],
        ),
        child: Icon(icon, size: 40, color: Colors.white),
      );

  Widget _gradientButton(
          {required String label,
          required IconData icon,
          required VoidCallback? onTap}) =>
      Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            gradient: const LinearGradient(colors: [_violet, _teal]),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: SizedBox(
                height: 56,
                child: Center(
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, color: Colors.white))
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, color: Colors.white, size: 22),
                            const SizedBox(width: 10),
                            Text(label,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800)),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _errorBox() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
              border:
                  Border.all(color: Colors.redAccent.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: Colors.redAccent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(_error!,
                      style: const TextStyle(
                          color: Colors.redAccent, fontSize: 13.5)),
                ),
              ],
            ),
          ),
        );

  Widget _buildJoinCreateView() {
    return Column(
      children: [
        const SizedBox(height: 12),
        _orb(MingCute.music_2_fill),
        const SizedBox(height: 22),
        const Text('Dengarkan bersama',
            style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5)),
        const SizedBox(height: 8),
        Text('Dengarkan musik sinkron bersama teman.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65), fontSize: 15)),
        const SizedBox(height: 28),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: _glass(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Buat ruang',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Kamu jadi Host, temanmu ikut mendengarkan.',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 13.5)),
              const SizedBox(height: 16),
              _gradientButton(
                  label: 'Buat Ruang (Host)',
                  icon: MingCute.add_circle_fill,
                  onTap: _busy ? null : _createParty),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: _glass(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Gabung dengan kode',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Minta kode ruang dari Host.',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 13.5)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(18),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.14)),
                ),
                child: TextField(
                  controller: _joinController,
                  enabled: !_busy,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _joinParty(),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                    LengthLimitingTextInputFormatter(6),
                  ],
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 6,
                      color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'KODE',
                    hintStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.25),
                        letterSpacing: 6),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _joinParty,
                  icon: const Icon(MingCute.group_fill, color: Colors.white),
                  label: const Text('Gabung (Guest)',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.28), width: 1.2),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ],
          ),
        ),
        _errorBox(),
      ],
    );
  }

  Widget _buildInPartyView() {
    final isHost = SupabasePartyService.currentRole == PartyRole.host;
    final role = isHost ? 'Host' : 'Guest';
    final code = SupabasePartyService.currentRoomCode ?? '???';

    return Column(
      children: [
        const SizedBox(height: 12),
        _orb(Icons.cell_tower_rounded,
            a: const Color(0xFF34D399), b: _teal),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFF34D399).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
                color: const Color(0xFF34D399).withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                    color: Color(0xFF34D399), shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text('Ruang aktif - $role',
                  style: const TextStyle(
                      color: Color(0xFF34D399),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          decoration: _glass(),
          child: Column(
            children: [
              Text('Kode ruang',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 14)),
              const SizedBox(height: 8),
              Text(code,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              TextButton.icon(
                onPressed: () => _copyCode(code),
                icon: const Icon(Icons.copy_rounded, size: 18, color: _teal),
                label: const Text('Salin kode',
                    style: TextStyle(
                        color: _teal, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(MingCute.user_3_fill,
                      color: Colors.white.withValues(alpha: 0.55), size: 20),
                  const SizedBox(width: 8),
                  Text('Peran: $role',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 15)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                isHost
                    ? 'Bagikan kode ini ke temanmu. Lagu yang kamu putar akan ikut terdengar di perangkat mereka.'
                    : 'Pemutaran musik Anda akan disinkronkan dengan Host.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 13,
                    height: 1.4),
              ),
            ],
          ),
        ),
        _errorBox(),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            onPressed: _busy ? null : _leaveParty,
            icon: const Icon(MingCute.exit_fill),
            label: const Text('Keluar dari Party',
                style: TextStyle(fontWeight: FontWeight.w800)),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent.withValues(alpha: 0.18),
              foregroundColor: Colors.redAccent,
              shape: const StadiumBorder(
                  side: BorderSide(color: Color(0x66FF5252))),
            ),
          ),
        ),
      ],
    );
  }
}
