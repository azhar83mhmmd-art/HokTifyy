import 'package:flutter/material.dart';
import 'package:streambeats/core/theme/app_theme.dart';
import 'package:streambeats/screens/widgets/snackbar.dart';
import 'package:streambeats/services/app_icon_service.dart';

/// Dialog galeri "Gaya ikon aplikasi" (grid, kartu glass, pilihan bertanda).
Future<void> showAppIconPicker(BuildContext context, int current) async {
  final chosen = await showDialog<int>(
    context: context,
    builder: (_) => _AppIconPickerDialog(current: current),
  );
  if (chosen == null || chosen == current) return;
  final ok = await AppIconService.set(chosen);
  SnackbarService.showMessage(ok
      ? 'Ikon diganti. Ikon baru bisa muncul beberapa detik kemudian.'
      : 'Gagal mengganti ikon.');
}

class _AppIconPickerDialog extends StatefulWidget {
  const _AppIconPickerDialog({required this.current});
  final int current;

  @override
  State<_AppIconPickerDialog> createState() => _AppIconPickerDialogState();
}

class _AppIconPickerDialogState extends State<_AppIconPickerDialog> {
  late int _sel = widget.current;

  @override
  Widget build(BuildContext context) {
    final names = AppIconService.names;
    return Dialog(
      backgroundColor: Default_Theme.surfaceColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: Default_Theme.outlineColor),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Gaya ikon aplikasi',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                itemCount: names.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.78,
                ),
                itemBuilder: (context, i) {
                  final idx = i + 1;
                  final selected = idx == _sel;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _sel = idx),
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: selected
                                  ? Colors.white
                                  : Default_Theme.outlineColor,
                              width: selected ? 2.5 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/app_icons/icon_${idx.toString().padLeft(2, '0')}.png',
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              cacheWidth: 112,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          names[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : Default_Theme.primaryColor2,
                            fontSize: 11.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, _sel),
                    child: const Text('Oke',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
