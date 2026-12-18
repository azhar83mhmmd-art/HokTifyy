import 'package:flutter/material.dart';
import 'vy_icons.dart';
import 'au/au_tokens.dart';

/// Judul bagian Auvalys: 13/16 SemiBold, abu muted, sisi 16 dp.
class VySectionTitle extends StatelessWidget {
  const VySectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 20, 32, 8),
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AuText.chip.copyWith(color: AuColors.muted)),
      );
}

/// Kartu grup Auvalys berisi baris-baris [VyRow]: permukaan S1, sudut 16,
/// garis pemisah 1 dp dengan inset 16 di kedua sisi.
class VyCard extends StatelessWidget {
  const VyCard({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Divider(height: 1, thickness: 1, color: AuColors.line)));
      }
      rows.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AuRadius.card),
        child: ColoredBox(color: AuColors.surface, child: Column(children: rows)),
      ),
    );
  }
}

/// Baris grup Auvalys: tinggi minimal 56, padding 16 x 8, ikon polos 22 dp
/// berwarna tinta, judul, deskripsi 2 dp di bawahnya, chevron 20 dp.
/// Parameter [color] dipertahankan agar pemanggil lama tetap jalan.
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              VyIcon(icon, size: 22, color: AuColors.text),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AuText.item),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!, style: AuText.small),
                    ),
                ]),
              ),
              const SizedBox(width: 8),
              trailing ??
                  (onTap == null
                      ? const SizedBox.shrink()
                      : const VyIcon('chevron_right', size: 20, color: AuColors.faint)),
            ]),
          ),
        ),
      );
}
