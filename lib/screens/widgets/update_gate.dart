import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FontFeature, ImageFilter;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:open_file/open_file.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:streambeats/core/config/app_config.dart';

const _repo = AppConfig.githubRepo == ''
    ? 'azhar83mhmmd-art/HokTifyy'
    : AppConfig.githubRepo;

const _violet = Color(0xFF4A5060);
const _teal = Color(0xFF8B92A0);
const _green = Color(0xFF34D399);

/// Catatan bawaan bila rilis GitHub tidak punya daftar perubahan.
const _fallbackNotes = <String>[
  'Ambient Mode dan Layar Malam baru',
  'Informasi lagu dan baterai saat ponsel dicas',
  'Statistik dan peringkat pendengar tetap lengkap',
  'Pengaturan lebih ringkas dan fokus ke tampilan',
];

enum _Phase { available, downloading, ready, error }

/// Kartu pembaruan: cek rilis GitHub, unduh APK langsung di aplikasi (dengan
/// progres), lalu buka pemasang Android. Tidak membuka GitHub.
class UpdateGate extends StatefulWidget {
  final Widget child;
  const UpdateGate({super.key, required this.child});

  /// Dipakai pop-up lama (UpdateService) agar semua pembaruan memakai kartu ini.
  /// Mengembalikan true bila kartu ini aktif dan menangani pembaruan.
  static bool show() {
    final s = _UpdateGateState._active;
    if (s == null) return false;
    unawaited(s._check(force: true));
    return true;
  }

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static _UpdateGateState? _active;

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
    reverseDuration: const Duration(milliseconds: 220),
  );

  String? _version; // tag rilis terbaru, mis. "v4.0.2+5"
  String _installed = '';
  List<String> _notes = _fallbackNotes;
  String? _dismissed;
  String? _apkUrl;
  int _apkSize = 0;

  _Phase _phase = _Phase.available;
  int _received = 0;
  double _speed = 0; // byte per detik
  String? _error;
  String? _filePath;
  http.Client? _client;
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    _active = this;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
  }

  @override
  void dispose() {
    if (_active == this) _active = null;
    WidgetsBinding.instance.removeObserver(this);
    _cancelled = true;
    _client?.close();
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

  /// Pilih APK sesuai arsitektur perangkat; cadangan: universal, lalu APK pertama.
  static Future<Map<String, Object>?> _pickAsset(List assets) async {
    final apks = <Map<String, Object>>[];
    for (final a in assets) {
      final name = (a['name'] ?? '').toString();
      final url = (a['browser_download_url'] ?? '').toString();
      if (name.endsWith('.apk') && url.isNotEmpty) {
        apks.add({'name': name, 'url': url, 'size': (a['size'] as num?)?.toInt() ?? 0});
      }
    }
    if (apks.isEmpty) return null;
    try {
      if (Platform.isAndroid) {
        final abis = (await DeviceInfoPlugin().androidInfo).supportedAbis;
        for (final abi in abis) {
          for (final a in apks) {
            if ((a['name'] as String).contains(abi)) return a;
          }
        }
      }
    } catch (_) {}
    for (final a in apks) {
      if ((a['name'] as String).contains('universal')) return a;
    }
    return apks.first;
  }

  Future<void> _check({bool force = false}) async {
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
      if (!mounted || (!force && tag == _dismissed)) return;
      if (_compare(tag, info.version, int.tryParse(info.buildNumber) ?? 0) >
          0) {
        final asset = await _pickAsset(data['assets'] as List? ?? const []);
        if (!mounted) return;
        setState(() {
          _version = tag;
          _installed = info.version;
          _notes = _parseNotes(data['body']);
          _apkUrl = asset?['url'] as String?;
          _apkSize = (asset?['size'] as int?) ?? 0;
          _phase = _Phase.available;
          _error = null;
          _received = 0;
          _filePath = null;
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
    if (_version == null || _phase == _Phase.downloading) return;
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _anim.reverse();
    }
    if (!mounted) return;
    setState(() {
      _dismissed = _version;
      _version = null;
    });
  }

  // ---------- unduh dan pasang ----------

  Future<void> _startDownload() async {
    final url = _apkUrl;
    if (url == null) {
      setState(() {
        _phase = _Phase.error;
        _error = 'Berkas APK tidak ditemukan di rilis ini.';
      });
      return;
    }
    HapticFeedback.lightImpact();
    _cancelled = false;
    setState(() {
      _phase = _Phase.downloading;
      _received = 0;
      _speed = 0;
      _error = null;
    });
    final client = _client = http.Client();
    IOSink? sink;
    try {
      final req = http.Request('GET', Uri.parse(url))
        ..headers['User-Agent'] = 'Vynora';
      final res = await client.send(req).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        throw Exception('Server menjawab ${res.statusCode}');
      }
      final total = (res.contentLength ?? 0) > 0 ? res.contentLength! : _apkSize;
      if (total > 0 && mounted) setState(() => _apkSize = total);

      final dir = await getTemporaryDirectory();
      final tag = (_version ?? 'update').replaceAll(RegExp(r'[^0-9A-Za-z.+_-]'), '_');
      final file = File('${dir.path}/Vynora_$tag.apk');
      if (await file.exists()) await file.delete();
      sink = file.openWrite();

      var received = 0;
      var tickBytes = 0;
      var tick = DateTime.now();
      await for (final chunk in res.stream) {
        if (_cancelled) break;
        sink.add(chunk);
        received += chunk.length;
        final now = DateTime.now();
        final ms = now.difference(tick).inMilliseconds;
        if (ms >= 300) {
          final inst = (received - tickBytes) * 1000 / ms;
          _speed = _speed == 0 ? inst : _speed * 0.6 + inst * 0.4;
          tickBytes = received;
          tick = now;
          if (mounted) setState(() => _received = received);
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;

      if (_cancelled) {
        try {
          await file.delete();
        } catch (_) {}
        return;
      }
      if (total > 0 && received < total) {
        throw Exception('Unduhan tidak lengkap, coba lagi');
      }
      if (!mounted) return;
      setState(() {
        _received = received;
        _filePath = file.path;
        _phase = _Phase.ready;
      });
      await _install();
    } catch (e) {
      if (_cancelled) return;
      if (mounted) {
        setState(() {
          _phase = _Phase.error;
          _error = 'Gagal mengunduh: ${e.toString().replaceAll('Exception: ', '')}';
        });
      }
    } finally {
      await sink?.close();
      client.close();
      if (_client == client) _client = null;
    }
  }

  void _cancelDownload() {
    _cancelled = true;
    _client?.close();
    if (mounted) {
      setState(() {
        _phase = _Phase.available;
        _received = 0;
        _speed = 0;
      });
    }
  }

  Future<void> _install() async {
    final path = _filePath;
    if (path == null) return;
    if (Platform.isAndroid) {
      var st = await Permission.requestInstallPackages.status;
      if (!st.isGranted) st = await Permission.requestInstallPackages.request();
      if (!st.isGranted) {
        if (mounted) {
          setState(() => _error =
              'Izinkan "Pasang aplikasi tidak dikenal" untuk Vynora, lalu ketuk Pasang lagi.');
        }
        return;
      }
    }
    final r = await OpenFile.open(path,
        type: 'application/vnd.android.package-archive');
    if (!mounted) return;
    setState(() => _error = r.type == ResultType.done
        ? null
        : 'Gagal membuka pemasang: ${r.message}');
  }

  // ---------- tampilan ----------

  String _mb(num bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');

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
                      filter: ImageFilter.blur(sigmaX: 9 * t, sigmaY: 9 * t),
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
    final mq = MediaQuery.of(context);
    final maxH = mq.size.height * 0.9;
    // Batasi pembesaran teks sistem agar kartu tidak meluap.
    final scaler = mq.textScaler.clamp(maxScaleFactor: 1.2);
    return MediaQuery(
      data: mq.copyWith(textScaler: scaler),
      child: Padding(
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
                          child: AnimatedSize(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: _content(latest),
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
      ),
    );
  }

  Widget _content(String latest) {
    final downloading = _phase == _Phase.downloading;
    final ready = _phase == _Phase.ready;
    final title = downloading
        ? 'Mengunduh pembaruan'
        : ready
            ? 'Siap dipasang'
            : 'Pembaruan tersedia';
    final body = downloading
        ? 'Vynora $latest sedang diunduh. Biarkan aplikasi terbuka sampai selesai.'
        : ready
            ? 'Unduhan selesai. Ketuk Pasang sekarang untuk memperbarui Vynora ke $latest.'
            : 'Vynora $latest sudah tersedia. Perbarui sekarang untuk fitur dan perbaikan terbaru.';

    return Column(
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
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: ready ? const [_green, _teal] : const [_violet, _teal]),
                boxShadow: [
                  BoxShadow(
                      color: (ready ? _green : _violet).withValues(alpha: 0.5),
                      blurRadius: 24,
                      offset: const Offset(0, 8)),
                ],
              ),
              child: Icon(
                  ready
                      ? Icons.check_rounded
                      : downloading
                          ? Icons.downloading_rounded
                          : Icons.arrow_upward_rounded,
                  color: Colors.white,
                  size: 30),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_installed.isNotEmpty) ...[
                        _versionPill(_installed, highlighted: false),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(Icons.east_rounded,
                              size: 18,
                              color: Colors.white.withValues(alpha: 0.5)),
                        ),
                      ],
                      _versionPill(latest, highlighted: true),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(title,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 27,
                height: 1.1,
                letterSpacing: -0.6,
                fontWeight: FontWeight.w800,
                decoration: TextDecoration.none)),
        const SizedBox(height: 8),
        Text(body,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.68),
                fontSize: 15,
                height: 1.45,
                decoration: TextDecoration.none)),
        const SizedBox(height: 20),
        if (downloading) _progressPanel() else if (!ready) _notesPanel(),
        if (_error != null) _errorBox(_error!),
        const SizedBox(height: 22),
        _buttons(),
      ],
    );
  }

  Widget _notesPanel() => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.055),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Yang baru',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.none)),
                const Spacer(),
                if (_apkSize > 0)
                  Text('${_mb(_apkSize)} MB',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 12.5,
                          decoration: TextDecoration.none)),
              ],
            ),
            const SizedBox(height: 10),
            for (final n in _notes) _noteRow(n),
          ],
        ),
      );

  Widget _progressPanel() {
    final frac = _apkSize > 0 ? (_received / _apkSize).clamp(0.0, 1.0) : 0.0;
    final pct = (frac * 100).floor();
    final known = _apkSize > 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(known ? '$pct%' : '...',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      fontFeatures: [FontFeature.tabularFigures()],
                      decoration: TextDecoration.none)),
              const Spacer(),
              if (_speed > 0)
                Text('${_mb(_speed)} MB/dtk',
                    style: TextStyle(
                        color: _teal.withValues(alpha: 0.9),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none)),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Stack(
              children: [
                Container(height: 10, color: Colors.white.withValues(alpha: 0.1)),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: frac),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                  builder: (_, v, __) => FractionallySizedBox(
                    widthFactor: v,
                    child: Container(
                      height: 10,
                      decoration: const BoxDecoration(
                          gradient: LinearGradient(colors: [_violet, _teal])),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
              known
                  ? '${_mb(_received)} dari ${_mb(_apkSize)} MB'
                  : '${_mb(_received)} MB diunduh',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 13,
                  decoration: TextDecoration.none)),
        ],
      ),
    );
  }

  Widget _errorBox(String msg) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: Colors.redAccent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(msg,
                    style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13.5,
                        height: 1.35,
                        decoration: TextDecoration.none)),
              ),
            ],
          ),
        ),
      );

  Widget _buttons() {
    return LayoutBuilder(builder: (context, c) {
      final narrow = c.maxWidth < 300;
      late final Widget secondary;
      late final Widget primary;
      switch (_phase) {
        case _Phase.downloading:
          secondary = _GlassButton(label: 'Batal', onTap: _cancelDownload);
          primary = const SizedBox.shrink();
          break;
        case _Phase.ready:
          secondary = _GlassButton(label: 'Nanti', onTap: _close);
          primary = _GradientButton(
              label: 'Pasang sekarang',
              icon: Icons.install_mobile_rounded,
              onTap: _install);
          break;
        case _Phase.error:
          secondary = _GlassButton(label: 'Tutup', onTap: _close);
          primary = _GradientButton(
              label: _filePath != null ? 'Pasang lagi' : 'Coba lagi',
              icon: Icons.refresh_rounded,
              onTap: _filePath != null ? _install : _startDownload);
          break;
        case _Phase.available:
          secondary = _GlassButton(label: 'Nanti', onTap: _close);
          primary = _GradientButton(
              label: 'Perbarui',
              icon: Icons.download_rounded,
              onTap: _startDownload);
          break;
      }
      if (_phase == _Phase.downloading) {
        return SizedBox(width: double.infinity, child: secondary);
      }
      if (narrow) {
        return Column(children: [
          SizedBox(width: double.infinity, child: primary),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: secondary),
        ]);
      }
      return Row(children: [
        Expanded(flex: 4, child: secondary),
        const SizedBox(width: 12),
        Expanded(flex: 6, child: primary),
      ]);
    });
  }

  Widget _versionPill(String v, {required bool highlighted}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient:
              highlighted ? const LinearGradient(colors: [_violet, _teal]) : null,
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
                  maxLines: 1,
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
  final IconData icon;
  final VoidCallback onTap;
  const _GradientButton(
      {required this.label, required this.icon, required this.onTap});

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
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: Colors.white, size: 21),
                        const SizedBox(width: 8),
                        Text(label,
                            maxLines: 1,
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
            ),
          ),
        ),
      );
}
