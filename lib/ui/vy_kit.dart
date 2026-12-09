import 'package:flutter/material.dart';
import 'vy_glass.dart';
import 'vy_icons.dart';

/// Judul bagian gaya iOS (huruf kecil kapital tipis).
class VySectionTitle extends StatelessWidget {
  const VySectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: Text(text.toUpperCase(),
            style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w600)),
      );
}

/// Kartu kaca berisi baris-baris [VyRow] dengan garis pemisah halus.
class VyCard extends StatelessWidget {
  const VyCard({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(const Padding(padding: EdgeInsets.only(left: 68), child: Divider(height: 1, thickness: 0.5, color: Color(0x1FFFFFFF))));
      rows.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: VyGlass(radius: 24, blur: 24, tint: const Color(0x14FFFFFF), child: Column(children: rows)),
    );
  }
}

/// Baris pengaturan gaya iOS: ikon dalam kotak berwarna, judul, subjudul, chevron.
class VyRow extends StatelessWidget {
  const VyRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color = const Color(0xFF34C759),
    this.trailing,
    this.onTap,
  });
  final String icon;
  final String title;
  final String? subtitle;
  final Color color;
  final Widget? trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(11)),
              child: Center(child: VyIcon(icon, size: 22)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w600)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: const TextStyle(color: Color(0xA6FFFFFF), fontSize: 13)),
                  ),
              ]),
            ),
            trailing ?? (onTap == null ? const SizedBox.shrink() : const VyIcon('chevron_right', size: 18, color: Color(0x80FFFFFF))),
          ]),
        ),
      );
}
