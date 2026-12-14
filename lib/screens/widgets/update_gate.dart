import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:streambeats/core/config/app_config.dart';
import 'package:url_launcher/url_launcher.dart';

const _repo = AppConfig.githubRepo == ''
    ? 'azhar83mhmmd-art/HokTifyy'
    : AppConfig.githubRepo;

/// Menampilkan kartu pembaruan bila rilis GitHub lebih baru.
class UpdateGate extends StatefulWidget {
  final Widget child;
  const UpdateGate({super.key, required this.child});
  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  String? _version;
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

  Future<void> _check() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(
          Uri.https('api.github.com', '/repos/$_repo/releases/latest'));
      req.headers.set('User-Agent', 'HokTifyy');
      final res = await req.close();
      if (res.statusCode != 200) return;
      final data = jsonDecode(await res.transform(utf8.decoder).join());
      final tag = data['tag_name'] as String;
      final info = await PackageInfo.fromPlatform();
      if (!mounted || tag == _dismissed) return;
      if (_compare(tag, info.version, int.tryParse(info.buildNumber) ?? 0) >
          0) {
        setState(() => _version = tag);
      }
    } catch (_) {
      // Tanpa internet: coba lagi saat aplikasi dibuka kembali.
    } finally {
      client.close();
    }
  }

  void _close() => setState(() {
        _dismissed = _version;
        _version = null;
      });

  @override
  Widget build(BuildContext context) {
    final version = _version;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (version != null) ...[
          GestureDetector(
              onTap: _close, child: const ColoredBox(color: Colors.black54)),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                builder: (context, t, child) => Transform.translate(
                    offset: Offset(0, 80 * (1 - t)), child: child),
                child: _card(version.replaceFirst('v', '').split('+').first),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _card(String version) => Padding(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Material(
            color: const Color(0xFFFDFDFF),
            elevation: 24,
            borderRadius: BorderRadius.circular(32),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const LinearGradient(
                          colors: [Color(0xFF7C5CFF), Color(0xFF2DD4BF)]),
                    ),
                    child: const Icon(Icons.rocket_launch_rounded,
                        color: Colors.white, size: 28),
                  ),
                  const SizedBox(height: 16),
                  const Text('Pembaruan tersedia',
                      style: TextStyle(
                          color: Color(0xFF0E1013),
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                      'HokTifyy $version sudah tersedia. Perbarui sekarang '
                      'untuk fitur dan perbaikan terbaru.',
                      style: const TextStyle(
                          color: Color(0xFF4A4F59), fontSize: 15, height: 1.45)),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _close,
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              foregroundColor: const Color(0xFF0E1013),
                              shape: const StadiumBorder()),
                          child: const Text('Nanti'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => launchUrl(
                              Uri.parse(
                                  'https://github.com/$_repo/releases/latest'),
                              mode: LaunchMode.externalApplication),
                          style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              backgroundColor: const Color(0xFF6B4BF5),
                              foregroundColor: Colors.white,
                              shape: const StadiumBorder()),
                          child: const Text('Perbarui'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
