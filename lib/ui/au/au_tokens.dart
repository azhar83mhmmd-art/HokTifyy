// Token desain bergaya Auvalys (palet netral, skala sudut, kaca) untuk Vynora.
// Hanya tampilan: nama dan logo aplikasi tetap Vynora.
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';

/// Palet netral gelap Auvalys: halaman, permukaan, tinta.
class AuColors {
  AuColors._();

  static const background = Color(0xFF0B0C0F);
  static const surface = Color(0xFF15171C);
  static const surfaceHigh = Color(0xFF1E2128);
  static const surfaceHigher = Color(0xFF292D36);
  static const line = Color(0x1AFFFFFF);
  static const text = Color(0xFFF2F4F7);
  static const muted = Color(0xFFB4BAC6);
  static const faint = Color(0xFF8B92A0);
  // Mode netral: aksen = tinta (tombol, switch, slider digambar dengan tinta).
  static const accent = Color(0xFFF2F4F7);
  static const accentSoft = Color(0x1FF2F4F7);
  static const onAccent = Color(0xFF0B0C0F);
  static const error = Color(0xFFFF8A80);
  static const scrim = Color(0x8C000000);
  static const sheetGroup = Color(0xFF313337);

  /// Selimut kaca bar (navbar, mini player): gelap 62 %.
  static const veil = Color(0x9E101216);
}

/// Skala sudut Auvalys: 4, 8, 12, 16, 24, 28 (lingkaran busur biasa).
class AuRadius {
  AuRadius._();

  static const double card = 16;
  static const double bigCard = 22;
  static const double tile = 16;
  static const double cover = 8;
  static const double sheet = 28;
  static const double dialog = 28;
  static const double mini = 24;
  static const double pill = 999;

  static BorderRadius all(double r) => BorderRadius.circular(r);
  static BorderRadius top(double r) =>
      BorderRadius.vertical(top: Radius.circular(r));
}

/// Skala teks Auvalys (Plus Jakarta Sans).
class AuText {
  AuText._();

  static const String family = 'PlusJakartaSans';

  static const display = TextStyle(
      fontFamily: family,
      fontSize: 34,
      height: 40 / 34,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      color: AuColors.text);
  static const hero = TextStyle(
      fontFamily: family,
      fontSize: 34,
      height: 38 / 34,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: AuColors.text);
  static const headline = TextStyle(
      fontFamily: family,
      fontSize: 28,
      height: 34 / 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: AuColors.text);
  static const playerHeadline = TextStyle(
      fontFamily: family,
      fontSize: 24,
      height: 30 / 24,
      fontWeight: FontWeight.w700,
      color: AuColors.text);
  static const title = TextStyle(
      fontFamily: family,
      fontSize: 20,
      height: 26 / 20,
      fontWeight: FontWeight.w700,
      color: AuColors.text);
  static const item = TextStyle(
      fontFamily: family,
      fontSize: 16,
      height: 22 / 16,
      fontWeight: FontWeight.w600,
      color: AuColors.text);
  static const itemSmall = TextStyle(
      fontFamily: family,
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w600,
      color: AuColors.text);
  static const body = TextStyle(
      fontFamily: family,
      fontSize: 16,
      height: 24 / 16,
      fontWeight: FontWeight.w400,
      color: AuColors.text);
  static const small = TextStyle(
      fontFamily: family,
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w500,
      color: AuColors.muted);
  static const caption = TextStyle(
      fontFamily: family,
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w500,
      fontFeatures: [FontFeature.tabularFigures()],
      color: AuColors.muted);
  static const button = TextStyle(
      fontFamily: family,
      fontSize: 15,
      height: 20 / 15,
      fontWeight: FontWeight.w600,
      color: AuColors.text);
  static const chip = TextStyle(
      fontFamily: family,
      fontSize: 13,
      height: 16 / 13,
      fontWeight: FontWeight.w600,
      color: AuColors.text);
  static const label = TextStyle(
      fontFamily: family,
      fontSize: 11,
      height: 14 / 11,
      fontWeight: FontWeight.w600,
      color: AuColors.text);
}

/// Kaca Auvalys untuk bar melayang (navbar, mini player): blur latar,
/// selimut gelap, kilau putih di tepi (terang kiri atas), bayangan lembut.
/// Kontrol di dalam halaman tidak memakai blur (lihat [AuControlGlass]).
class AuGlass extends StatelessWidget {
  const AuGlass({
    super.key,
    required this.child,
    this.radius = AuRadius.pill,
    this.blur = 22,
    this.veil = AuColors.veil,
    this.shadow = true,
    this.rimAlpha = 0.60,
    this.padding,
  });

  final Widget child;
  final double radius;
  final double blur;
  final Color veil;
  final bool shadow;
  final double rimAlpha;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      // bayangan: radius 24, geser (0, 4), hitam 10 % seperti Auvalys
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: shadow
            ? const [
                BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 24,
                    offset: Offset(0, 4)),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: CustomPaint(
            foregroundPainter: _AuRimPainter(radius, rimAlpha),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: r,
                color: veil,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x14FFFFFF), Color(0x00FFFFFF)],
                  stops: [0, 0.6],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _AuRimPainter extends CustomPainter {
  _AuRimPainter(this.radius, this.alpha);
  final double radius;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: alpha),
            Colors.white.withValues(alpha: 0.16),
            Colors.white.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: alpha * 0.5),
          ],
          stops: const [0, 0.35, 0.7, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_AuRimPainter o) => o.radius != radius || o.alpha != alpha;
}

/// Kaca kontrol Auvalys: isi putih tipis tanpa blur (murah), dipakai di
/// tombol dan chip di dalam halaman.
class AuControlGlass extends StatelessWidget {
  const AuControlGlass({
    super.key,
    required this.child,
    this.radius = AuRadius.pill,
    this.strong = false,
    this.padding,
  });

  final Widget child;
  final double radius;
  final bool strong;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          color: Colors.white.withValues(alpha: strong ? 0.18 : 0.12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: child,
      );
}

/// Kartu / grup Auvalys: permukaan S1, sudut 16, garis tipis 1 dp.
class AuSurface extends StatelessWidget {
  const AuSurface({
    super.key,
    required this.child,
    this.radius = AuRadius.card,
    this.color = AuColors.surface,
    this.padding,
    this.margin,
    this.onTap,
  });

  final Widget child;
  final double radius;
  final Color color;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
            borderRadius: r, side: const BorderSide(color: AuColors.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
        ),
      ),
    );
  }
}
