import 'dart:async';
import 'package:flutter/material.dart';
import '../ui/vy_icons.dart';
import 'vynora_home.dart';

/// Kartu Pengaturan: saklar Dynamic Island, preview animasi (ketuk untuk membesar/mengecil),
/// tes di layar sungguhan, geser posisi, dan jalan pintas ke galeri widget.
/// Pasang di setting_view.dart:   const VynoraIslandCard(),
class VynoraIslandCard extends StatefulWidget {
  const VynoraIslandCard({super.key});

  @override
  State<VynoraIslandCard> createState() => _VynoraIslandCardState();
}

class _VynoraIslandCardState extends State<VynoraIslandCard> with WidgetsBindingObserver {
  HomeStatus _st = HomeStatus.empty;
  bool _loaded = false;
  bool _expanded = false;
  bool _userTouched = false;
  bool _waitingPermission = false;
  double _offset = 0;
  Timer? _loop;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    // Demo otomatis: membesar lalu mengecil, berhenti jika pengguna mengetuk sendiri.
    _loop = Timer.periodic(const Duration(milliseconds: 2600), (_) {
      if (!mounted || _userTouched) return;
      setState(() => _expanded = !_expanded);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _loop?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) async {
    if (s != AppLifecycleState.resumed) return;
    await _refresh();
    // Setelah kembali dari layar izin, langsung nyalakan jika izin sudah diberikan.
    if (_waitingPermission && _st.hasPermission && !_st.enabled) {
      _waitingPermission = false;
      final n = await VynoraHome.setEnabled(true);
      if (mounted) setState(() => _st = n);
    }
  }

  Future<void> _refresh() async {
    final s = await VynoraHome.status();
    if (!mounted) return;
    setState(() {
      _st = s;
      _loaded = true;
      _offset = s.offsetDp.toDouble().clamp(-8, 48);
    });
  }

  Future<void> _toggle(bool on) async {
    if (on && !_st.hasPermission) {
      _waitingPermission = true;
      await VynoraHome.requestPermission();
      return;
    }
    final n = await VynoraHome.setEnabled(on);
    if (mounted) setState(() => _st = n);
  }

  @override
  Widget build(BuildContext context) {
    final on = _st.active;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF15191C),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0x14FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBox('island'),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Dynamic Island',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(_subtitle(),
                        style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 14)),
                  ],
                ),
              ),
              Switch.adaptive(
                value: on,
                onChanged: (!_loaded || !_st.supported) ? null : _toggle,
                activeColor: Colors.white,
                activeTrackColor: const Color(0xFF34C759),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _styleChips(),
          const SizedBox(height: 12),
          _preview(),
          const SizedBox(height: 6),
          const Center(
            child: Text('Ketuk untuk membesar atau mengecil',
                style: TextStyle(color: Color(0x80FFFFFF), fontSize: 12)),
          ),
          if (on) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('Posisi', style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 13)),
                Expanded(
                  child: Slider(
                    value: _offset,
                    min: -8,
                    max: 48,
                    onChanged: (v) => setState(() => _offset = v),
                    onChangeEnd: (v) => VynoraHome.setOffset(v.round()),
                    activeColor: Colors.white,
                    inactiveColor: const Color(0x33FFFFFF),
                  ),
                ),
                Text('${_offset.round()} dp',
                    style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12)),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: _pill('Tes di layar', 'play', on ? VynoraHome.preview : null, primary: true)),
              const SizedBox(width: 10),
              Expanded(child: _pill('Widget', 'widgets', VynoraHome.openSettings)),
            ],
          ),
        ],
      ),
    );
  }

  String _subtitle() {
    if (!_loaded) return 'Memuat...';
    if (!_st.supported) return 'Tidak didukung di perangkat ini';
    if (_st.active) return _st.running ? 'Aktif dan berjalan' : 'Aktif';
    if (!_st.hasPermission) return 'Butuh izin tampil di atas aplikasi lain';
    return 'Mati';
  }

  static const _styleNames = ['Hitam', 'Kaca bening', 'Warna lagu'];

  Widget _styleChips() => Row(
        children: [
          for (var i = 0; i < _styleNames.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () async {
                  setState(() => _st = HomeStatus.fromMap({
                        'supported': _st.supported,
                        'hasPermission': _st.hasPermission,
                        'enabled': _st.enabled,
                        'running': _st.running,
                        'offsetDp': _st.offsetDp,
                        'canPinWidget': _st.canPinWidget,
                        'widgetCount': _st.widgetCount,
                        'style': i,
                      }));
                  final n = await VynoraHome.setStyle(i);
                  if (mounted) setState(() => _st = n);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _st.style == i ? Colors.white : const Color(0x1FFFFFFF),
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: Text(_styleNames[i],
                      style: TextStyle(
                        color: _st.style == i ? const Color(0xFF0B1210) : Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      )),
                ),
              ),
            ),
          ],
        ],
      );

  Widget _iconBox(String name) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: const Color(0x1FB7F7D2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(child: VyIcon(name, size: 26, color: const Color(0xFFF4F7FA))),
      );

  Widget _pill(String text, String icon, VoidCallback? onTap, {bool primary = false}) {
    final fg = primary ? const Color(0xFF0B1210) : Colors.white;
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: primary ? Colors.white : const Color(0x1FFFFFFF),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              VyIcon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(text, style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  /// Preview: pil hitam di atas "layar" mini. Berganti antara kompak dan lebar.
  Widget _preview() {
    return GestureDetector(
      onTap: () => setState(() {
        _userTouched = true;
        _expanded = !_expanded;
      }),
      child: Container(
        height: 130,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1B3A2F), Color(0xFF10161A), Color(0xFF2A2044)],
          ),
        ),
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.only(top: 14),
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutBack,
            width: _expanded ? (w - 40).clamp(200.0, 300.0) : 120,
            height: _expanded ? 96 : 32,
            padding: EdgeInsets.symmetric(horizontal: _expanded ? 16 : 10),
            decoration: BoxDecoration(
              color: _st.style == 1 ? const Color(0x66000000) : Colors.black,
              borderRadius: BorderRadius.circular(_expanded ? 28 : 18),
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            clipBehavior: Clip.antiAlias,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: _expanded ? _big() : _small(),
            ),
          );
        }),
      ),
    );
  }

  Widget _small() => Row(
        key: const ValueKey('s'),
        children: const [
          VyIcon('eq', size: 16, color: Color(0xFF8FE8FF)),
          Spacer(),
          CircleAvatar(radius: 9, backgroundColor: Color(0xFF3A4A44), child: VyIcon('note', size: 11)),
        ],
      );

  Widget _big() => Column(
        key: const ValueKey('b'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: const Color(0xFF26332E), borderRadius: BorderRadius.circular(12)),
                child: const Center(child: VyIcon('note', size: 24)),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Contoh Lagu',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                    Text('Vynora', style: TextStyle(color: Color(0x99FFFFFF), fontSize: 12)),
                  ],
                ),
              ),
              const VyIcon('eq', size: 20, color: Color(0xFF8FE8FF)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              const VyIcon('prev', size: 26),
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Center(child: VyIcon('pause', size: 20, color: Colors.black)),
              ),
              const VyIcon('next', size: 26),
            ],
          ),
        ],
      );
}
