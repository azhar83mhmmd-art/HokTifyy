import 'dart:ui';
import 'package:flutter/material.dart';
import 'vy_icons.dart';
import '../dynamic_island/vynora_home.dart';

/// Kaca natural: blur latar + tint tipis + kilau putih di sudut kiri atas (bukan pelangi).
/// Letakkan di atas konten berwarna supaya blurnya terlihat (navbar, mini player, kartu).
class VyGlass extends StatelessWidget {
  const VyGlass({
    super.key,
    required this.child,
    this.radius = 28,
    this.blur = 28,
    this.tint = const Color(0x1AFFFFFF),
    this.padding,
  });

  final Widget child;
  final double radius;
  final double blur;
  final Color tint;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: CustomPaint(
          foregroundPainter: _RimPainter(radius),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [tint, tint.withOpacity(tint.opacity * 0.45)],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _RimPainter extends CustomPainter {
  _RimPainter(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xCCFFFFFF), Color(0x33FFFFFF), Color(0x14FFFFFF), Color(0x66FFFFFF)],
          stops: [0, 0.32, 0.7, 1],
        ).createShader(rect),
    );
    // sorot lembut dari atas
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.7, -1.1),
          radius: 1.2,
          colors: [Color(0x26FFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RimPainter o) => o.radius != radius;
}

/// Baris menu siap pasang di halaman Pengaturan Flutter:
///   VynoraIslandTile()   // membuka pengaturan Dynamic Island & Widget (native)
class VynoraIslandTile extends StatelessWidget {
  const VynoraIslandTile({super.key});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: VynoraHome.openSettings,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: const [
            VyIcon('island', size: 24),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dynamic Island dan widget',
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                  SizedBox(height: 2),
                  Text('Gaya, isi, posisi, widget',
                      style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 14)),
                ],
              ),
            ),
            VyIcon('chevron_right', size: 20, color: Color(0x99FFFFFF)),
          ],
        ),
      ),
    );
  }
}
