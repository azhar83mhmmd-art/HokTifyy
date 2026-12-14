import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:streambeats/core/config/app_config.dart';
import 'package:url_launcher/url_launcher.dart';

const _repo = AppConfig.githubRepo == ''
    ? 'azhar83mhmmd-art/HokTifyy'
    : AppConfig.githubRepo;

const _violet = Color(0xFF7C5CFF);
const _teal = Color(0xFF2DD4BF);

/// Catatan bawaan bila rilis GitHub tidak punya daftar perubahan.
const _fallbackNotes = <String>[
  'Navigasi dan mini player Liquid Glass yang lebih halus',
  'Statistik dan peringkat pendengar tetap lengkap',
  'Pengaturan lebih ringkas dan fokus ke tampilan',
  'Perbaikan stabilitas dan performa',
];

/// Menampilkan kartu pembaruan bila rilis GitHub lebih baru.
class UpdateGate extends StatefulWidget {
  final Widget child;
  const UpdateGate({super.key, required this.child});
  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
    reverseDuration: const Duration(milliseconds: 220),
  );

  String? _version; // tag rilis terbaru, mis. "v4.0.2+5"
  String _installed = '';
  List<String> _notes = _fallbackNotes;
  String? _dismissed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _anim.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  /// Positif bila tag "v4.0.2+57" lebih baru daripada yang terpasang.
  static int _compare(String tag, String version, int build) {
    final parts = tag.replaceFirst('v', '').split('+');
    final a = parts.first.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final b = version.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final d = (i < a.length ? a[i] : 0) - (i < b.length ? b[i] : 0);
      if (d != 0) return d;
    }
    // APK per-ABI menambah kelipatan 1000 pada nomor build.
    return (parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0) % 1000 -
        build % 1000;
  }

  /// Mengambil butir perubahan dari isi rilis GitHub (baris berawalan - atau *).
  static List<String> _parseNotes(Object? body) {
    if (body is! String) return _fallbackNotes;
    final out = <String>[];
    for (final raw in body.split('\n')) {
      final line = raw.trim();
      if (!(line.startsWith('- ') ||
          line.startsWith('* ') ||
          line.startsWith('• '))) {
        continue;
      }
      var t = line.substring(2).trim();
      t = t
          .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m[1]!)
          .replaceAll(RegExp(r'[*_`#]'), '')
          .trim();
      if (t.isEmpty) continue;
      if (t.length > 72) t = '${t.substring(0, 69).trimRight()}...';
      out.add(t);
      if (out.length == 4) break;
    }
    return out.isEmpty ? _fallbackNotes : out;
  }

  Future<void> _check() async {
    if (_version != null) return; // kartu sedang tampil
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(
          Uri.https('api.github.com', '/repos/$_repo/releases/latest'));
      req.headers.set('User-Agent', 'Vynora');
      final res = await req.close();
      if (res.statusCode != 200) return;
      final data = jsonDecode(await res.transform(utf8.decoder).join());
      final tag = data['tag_name'] as String;
      final info = await PackageInfo.fromPlatform();
      if (!mounted || tag == _dismissed) return;
      if (_compare(tag, info.version, int.tryParse(info.buildNumber) ?? 0) >
          0) {
        setState(() {
          _version = tag;
          _installed = info.version;
          _notes = _parseNotes(data['body']);
        });
        if (MediaQuery.disableAnimationsOf(context)) {
          _anim.value = 1;
        } else {
          unawaited(_anim.forward(from: 0));
        }
      }
    } catch (_) {
      // Tanpa internet: coba lagi saat aplikasi dibuka kembali.
    } finally {
      client.close();
    }
  }

  Future<void> _close() async {
    if (_version == null) return;
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _anim.reverse();
    }
    if (!mounted) return;
    setState(() {
      _dismissed = _version;
      _version = null;
    });
  }

  Future<void> _update() => launchUrl(
      Uri.parse('https://github.com/$_repo/releases/latest'),
      mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final version = _version;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (version != null)
          AnimatedBuilder(
            animation: _anim,
            builder: (context, _) {
              final t = Curves.easeOutCubic.transform(_anim.value);
              final lift = Curves.easeOutBack.transform(_anim.value);
              return Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _close,
                    child: BackdropFilter(
                      filter:
                          ImageFilter.blur(sigmaX: 9 * t, sigmaY: 9 * t),
                      child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.58 * t)),
                    ),
                  ),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Opacity(
                        opacity: t.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, 90 * (1 - lift)),
                          child: _card(context,
                              version.replaceFirst('v', '').split('+').first),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _card(BuildContext context, String latest) {
    final maxH = MediaQuery.sizeOf(context).height * 0.86;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 440, maxHeight: maxH),
        child: Semantics(
          container: true,
          label: 'Pembaruan tersedia, Vynora $latest',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(36),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16), width: 1),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xF0222036), Color(0xF50E1013)],
                  ),
                ),
                child: Stack(
                  children: [
                    // Cahaya lembut di sudut kanan atas.
                    Positioned(
                      top: -70,
                      right: -50,
                      child: IgnorePointer(
                        child: Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(colors: [
                              _violet.withValues(alpha: 0.55),
                              _teal.withValues(alpha: 0.18),
                              Colors.transparent,
                            ], stops: const [0, 0.5, 1]),
                          ),
                        ),
                      ),
                    ),
                    Material(
                      type: MaterialType.transparency,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: Container(
                                width: 38,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                            Row(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [_violet, _teal]),
                                    boxShadow: [
                                      BoxShadow(
                                          color:
                                              _violet.withValues(alpha: 0.5),
                                          blurRadius: 24,
                                          offset: const Offset(0, 8)),
                                    ],
                                  ),
                                  child: const Icon(
                                      Icons.arrow_upward_rounded,
                                      color: Colors.white,
                                      size: 30),
                                ),
                                const Spacer(),
                                if (_installed.isNotEmpty)
                                  _versionPill(_installed, highlighted: false),
                                if (_installed.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    child: Icon(Icons.east_rounded,
                                        size: 18,
                                        color:
                                            Colors.white.withValues(alpha: 0.5)),
                                  ),
                                _versionPill(latest, highlighted: true),
                              ],
                            ),
                            const SizedBox(height: 22),
                            const Text('Pembaruan tersedia',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 27,
                                    height: 1.1,
                                    letterSpacing: -0.6,
                                    fontWeight: FontWeight.w800,
                                    decoration: TextDecoration.none)),
                            const SizedBox(height: 8),
                            Text(
                                'Vynora $latest sudah tersedia. Perbarui '
                                'sekarang untuk fitur dan perbaikan terbaru.',
                                style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.68),
                                    fontSize: 15,
                                    height: 1.45,
                                    decoration: TextDecoration.none)),
                            const SizedBox(height: 20),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.055),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                    color:
                                        Colors.white.withValues(alpha: 0.08)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Yang baru',
                                      style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.9),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.none)),
                                  const SizedBox(height: 10),
                                  for (final n in _notes) _noteRow(n),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),
                            Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: _GlassButton(
                                      label: 'Nanti', onTap: _close),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 6,
                                  child: _GradientButton(
                                      label: 'Perbarui', onTap: _update),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _versionPill(String v, {required bool highlighted}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: highlighted
              ? const LinearGradient(colors: [_violet, _teal])
              : null,
          color: highlighted ? null : Colors.white.withValues(alpha: 0.08),
          border: highlighted
              ? null
              : Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Text(v,
            style: TextStyle(
                color: highlighted
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.72),
                fontSize: 13,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.none)),
      );

  Widget _noteRow(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _teal.withValues(alpha: 0.18),
              ),
              child: const Icon(Icons.check_rounded, size: 14, color: _teal),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 14,
                      height: 1.35,
                      decoration: TextDecoration.none)),
            ),
          ],
        ),
      );
}

class _GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _GlassButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: 0.08),
        shape: StadiumBorder(
            side: BorderSide(color: Colors.white.withValues(alpha: 0.2))),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 54,
            child: Center(
              child: Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none)),
            ),
          ),
        ),
      );
}

class _GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _GradientButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: const LinearGradient(colors: [_violet, _teal]),
          boxShadow: [
            BoxShadow(
                color: _violet.withValues(alpha: 0.45),
                blurRadius: 22,
                offset: const Offset(0, 8)),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: SizedBox(
              height: 54,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.download_rounded,
                      color: Colors.white, size: 21),
                  const SizedBox(width: 8),
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.none)),
                ],
              ),
            ),
          ),
        ),
      );
}
