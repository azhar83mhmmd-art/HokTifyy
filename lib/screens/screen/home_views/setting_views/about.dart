import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:iconsx_plus/iconsx_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const _violet = Color(0xFF7C5CFF);
const _teal = Color(0xFF2DD4BF);

/// Tentang Aplikasi, dengan kartu glassmorphism di atas latar bercahaya lembut.
class About extends StatefulWidget {
  const About({super.key});

  @override
  State<About> createState() => _AboutState();
}

class _AboutState extends State<About> with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000));
  late final Future<PackageInfo> _info = PackageInfo.fromPlatform();
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
    } else {
      _enter.forward();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  Future<void> _launchURL(String urlString) async {
    try {
      await launchUrl(Uri.parse(urlString), mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Error launching URL: $e');
    }
  }

  /// Muncul berurutan: fade + naik sedikit.
  Widget _reveal(int index, Widget child) {
    final start = (index * 0.12).clamp(0.0, 0.7);
    final curve = CurvedAnimation(
        parent: _enter,
        curve: Interval(start, (start + 0.4).clamp(0.0, 1.0),
            curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
            .animate(curve),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _GlowBackground(),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    _topBar(context),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                        child: Column(
                          children: [
                            _reveal(0, _hero()),
                            const SizedBox(height: 28),
                            _reveal(1, _developerCard()),
                            const SizedBox(height: 26),
                            _reveal(2, _sectionLabel('HUBUNGI & DUKUNG KAMI')),
                            const SizedBox(height: 12),
                            _reveal(
                              3,
                              _linkTile(
                                icon: MingCute.whatsapp_fill,
                                title: 'Saluran WhatsApp',
                                subtitle: 'Ikuti pembaruan di WhatsApp',
                                onTap: () => _launchURL(
                                    'https://whatsapp.com/channel/0029Vb99yLaK0IBgYkp9KR2q'),
                              ),
                            ),
                            const SizedBox(height: 36),
                            _reveal(4, _footer()),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) => SizedBox(
        height: 68,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 72),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Tentang Aplikasi',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700)),
              ),
            ),
            Positioned(
              left: 14,
              child: IconButton(
                tooltip: 'Kembali',
                onPressed: () => Navigator.of(context).maybePop(),
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(46),
                  backgroundColor: Colors.white.withValues(alpha: 0.07),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                ),
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      );

  Widget _hero() => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(34),
              boxShadow: [
                BoxShadow(
                    color: _violet.withValues(alpha: 0.35),
                    blurRadius: 50,
                    spreadRadius: 2),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.28),
                    Colors.white.withValues(alpha: 0.05),
                  ],
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset('assets/icons/hoktifyy_logo.png',
                    width: 104, height: 104, fit: BoxFit.cover),
              ),
            ),
          ),
          const SizedBox(height: 26),
          const Text('Vynora',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8)),
          const SizedBox(height: 8),
          Text('Pemutar Musik Bebas Iklan & Kustom',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.62), fontSize: 15)),
          const SizedBox(height: 16),
          FutureBuilder<PackageInfo>(
            future: _info,
            builder: (context, snap) {
              final text = snap.hasData
                  ? 'Versi ${snap.data!.version}  ·  Build ${snap.data!.buildNumber}'
                  : 'Memuat versi...';
              return _Glass(
                radius: 99,
                blur: 12,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(text,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              );
            },
          ),
        ],
      );

  Widget _developerCard() => _Glass(
        radius: 26,
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_violet, _teal]),
                boxShadow: [
                  BoxShadow(
                      color: _violet.withValues(alpha: 0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 6)),
                ],
              ),
              child: const Text('A',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DEVELOPER',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6)),
                  const SizedBox(height: 4),
                  const Text('Azhar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _sectionLabel(String t) => Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Text(t,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6)),
        ),
      );

  Widget _linkTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      _Glass(
        radius: 24,
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            splashColor: Colors.white.withValues(alpha: 0.08),
            highlightColor: Colors.white.withValues(alpha: 0.04),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF25D366).withValues(alpha: 0.18),
                      border: Border.all(
                          color:
                              const Color(0xFF25D366).withValues(alpha: 0.4)),
                    ),
                    child: Icon(icon, color: const Color(0xFF25D366), size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text(subtitle,
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 13)),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded,
                      color: Colors.white.withValues(alpha: 0.35), size: 16),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _footer() => Column(
        children: [
          Text(
            'Berbasis StreamBeats © 2026 DuskCipher (GNU GPL v2 atau lebih baru).\n'
            'Source code oleh Valora Official Grup. Lihat berkas LICENSE & NOTICE.md.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.32),
                fontSize: 11.5,
                height: 1.5),
          ),
          const SizedBox(height: 10),
          Text('Dibuat dengan baik hati oleh Azhar',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4), fontSize: 12.5)),
        ],
      );
}

/// Kartu kaca: blur lembut, isi putih transparan, tepi tipis dengan sorot di atas.
class _Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry padding;
  const _Glass({
    required this.child,
    this.radius = 24,
    this.blur = 18,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.13),
                Colors.white.withValues(alpha: 0.04),
              ],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Cahaya lembut di latar supaya efek kaca terlihat natural.
class _GlowBackground extends StatelessWidget {
  const _GlowBackground();

  @override
  Widget build(BuildContext context) {
    Widget glow(Color c, double size) => IgnorePointer(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                c.withValues(alpha: 0.42),
                c.withValues(alpha: 0.0),
              ]),
            ),
          ),
        );
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF14111F), Color(0xFF0B0C10)]))),
          Positioned(top: -120, left: -100, child: glow(_violet, 380)),
          Positioned(top: 320, right: -160, child: glow(_teal, 360)),
          Positioned(bottom: -140, left: -60, child: glow(_violet, 320)),
        ],
      ),
    );
  }
}
