import 'package:flutter/material.dart';
import 'package:streambeats/core/widgets/vynora_ui.dart';
import 'package:streambeats/screens/screen/ambient/ambient_kit.dart';
import 'package:streambeats/screens/screen/ambient/ambient_screen.dart';
import 'package:streambeats/screens/screen/ambient/night_screen.dart';

/// Pengaturan Ambient Mode dan Layar Malam.
class AmbientSettingsScreen extends StatefulWidget {
  const AmbientSettingsScreen({super.key});
  @override
  State<AmbientSettingsScreen> createState() => _AmbientSettingsScreenState();
}

class _AmbientSettingsScreenState extends State<AmbientSettingsScreen> {
  final _s = AmbientSettings.instance;

  @override
  void initState() {
    super.initState();
    _s.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _set(VoidCallback f) {
    setState(f);
    _s.save();
  }

  Future<void> _pickTime(bool start) async {
    final cur = start ? _s.nightStartMin : _s.nightEndMin;
    final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60));
    if (t == null) return;
    _set(() {
      final m = t.hour * 60 + t.minute;
      if (start) {
        _s.nightStartMin = m;
      } else {
        _s.nightEndMin = m;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ambientThemes[_s.theme];
    return Scaffold(
      backgroundColor: const Color(0xFF0E1013),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        leading: const VynoraBackButton(),
        title: const Text('Ambient dan Layar Malam'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          _head('Ambient Mode',
              'Jam layar penuh bergaya kaca saat ponsel diisi daya.'),
          _card([
            _switch('Otomatis saat mengisi daya',
                'Terbuka sendiri ketika kabel dicolok dan aplikasi sedang dibuka',
                _s.ambientAuto, (v) => _set(() => _s.ambientAuto = v)),
            _label('Gaya jam'),
            _chips(clockStyleNames, _s.clockStyle,
                (i) => _set(() => _s.clockStyle = i), theme.a),
            _label('Tema warna'),
            _chips([for (final t in ambientThemes) t.name], _s.theme,
                (i) => _set(() => _s.theme = i), theme.a),
            _label('Kecerahan'),
            Slider(
              value: _s.ambientBrightness.clamp(0.1, 1.0),
              min: 0.1,
              max: 1.0,
              activeColor: theme.a,
              onChanged: (v) => setState(() => _s.ambientBrightness = v),
              onChangeEnd: (_) => _s.save(),
            ),
            _switch('Animasi latar', 'Matikan untuk menghemat baterai',
                _s.ambientAnim, (v) => _set(() => _s.ambientAnim = v)),
            _switch('Tampilkan baterai', '', _s.showBattery,
                (v) => _set(() => _s.showBattery = v)),
            _switch('Tampilkan lagu yang diputar', 'Cover, judul, dan artis',
                _s.showSong, (v) => _set(() => _s.showSong = v)),
            _switch('Tampilkan detik', 'Layar diperbarui tiap detik',
                _s.showSeconds, (v) => _set(() => _s.showSeconds = v)),
            _open('Buka Ambient Mode', theme.a,
                () => Navigator.of(context).push(ambientRoute(const AmbientScreen()))),
          ]),
          const SizedBox(height: 28),
          _head('Layar Malam',
              'Jam digital redup untuk menemani saat beristirahat.'),
          _card([
            _label('Warna jam'),
            _chips(nightColors.keys.toList(), _s.nightColor,
                (i) => _set(() => _s.nightColor = i),
                nightColors.values.elementAt(_s.nightColor)),
            _label('Kecerahan'),
            Slider(
              value: _s.nightBrightness.clamp(0.03, 0.8),
              min: 0.03,
              max: 0.8,
              activeColor: nightColors.values.elementAt(_s.nightColor),
              onChanged: (v) => setState(() => _s.nightBrightness = v),
              onChangeEnd: (_) => _s.save(),
            ),
            _switch('Format 24 jam', 'Matikan untuk format 12 jam (AM/PM)',
                _s.night24, (v) => _set(() => _s.night24 = v)),
            _switch('Tampilkan tanggal', '', _s.nightShowDate,
                (v) => _set(() => _s.nightShowDate = v)),
            _switch('Informasi tambahan', 'Level baterai',
                _s.nightShowExtra, (v) => _set(() => _s.nightShowExtra = v)),
            _switch('Jadwal otomatis',
                'Terbuka sendiri pada jam tidur selama aplikasi dibuka',
                _s.nightSchedule, (v) => _set(() => _s.nightSchedule = v)),
            if (_s.nightSchedule) ...[
              _timeRow('Mulai', _s.nightStartMin, () => _pickTime(true)),
              _timeRow('Selesai', _s.nightEndMin, () => _pickTime(false)),
            ],
            _open('Buka Layar Malam',
                nightColors.values.elementAt(_s.nightColor),
                () => Navigator.of(context).push(ambientRoute(const NightScreen()))),
          ]),
          const SizedBox(height: 16),
          Text(
              'Ketuk layar saat Ambient atau Layar Malam tampil untuk menampilkan tombol keluar dan pengaturan cepat.',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5), fontSize: 13)),
        ],
      ),
    );
  }

  Widget _head(String t, String sub) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(sub,
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6), fontSize: 14)),
          ],
        ),
      );

  Widget _card(List<Widget> children) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
            color: const Color(0xFF1A1D21),
            borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Text(t,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 14,
                fontWeight: FontWeight.w700)),
      );

  Widget _chips(List<String> names, int sel, ValueChanged<int> on, Color accent) =>
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < names.length; i++)
            ChoiceChip(
              label: Text(names[i]),
              selected: i == sel,
              onSelected: (_) => on(i),
              selectedColor: accent.withValues(alpha: 0.28),
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              side: BorderSide(
                  color: i == sel ? accent : Colors.white.withValues(alpha: 0.12)),
              labelStyle: const TextStyle(color: Colors.white),
              showCheckmark: false,
            ),
        ],
      );

  Widget _switch(String t, String sub, bool v, ValueChanged<bool> on) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t, style: const TextStyle(color: Colors.white, fontSize: 15.5)),
        subtitle: sub.isEmpty
            ? null
            : Text(sub,
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55), fontSize: 12.5)),
        value: v,
        onChanged: on,
      );

  Widget _timeRow(String t, int minutes, VoidCallback onTap) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t, style: const TextStyle(color: Colors.white)),
        trailing: Text(timeMinLabel(minutes),
            style: const TextStyle(
                color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
        onTap: onTap,
      );

  Widget _open(String label, Color accent, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(
                backgroundColor: accent.withValues(alpha: 0.9),
                foregroundColor: Colors.black,
                shape: const StadiumBorder()),
            child: Text(label,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
          ),
        ),
      );
}
