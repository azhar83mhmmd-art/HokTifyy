import 'package:flutter/material.dart';
import 'package:streambeats/core/performance/performance_settings.dart';
import 'package:streambeats/core/widgets/vynora_ui.dart';

class LyricsSettingsScreen extends StatelessWidget {
  const LyricsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ps = PerformanceSettings.instance;
    return Scaffold(
      backgroundColor: const Color(0xFF0E1013),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        leading: const VynoraBackButton(),
        title: const Text('Lirik'),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([ps.mode, ps.lyricBlur]),
        builder: (context, _) {
          final editable = ps.mode.value == PerfMode.custom;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                tileColor: const Color(0xFF1A1D20),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22)),
                title: const Text('Blur baris lirik',
                    style: TextStyle(color: Colors.white)),
                subtitle: editable
                    ? null
                    : const Text('Bisa diubah di Performa, mode Kustom.',
                        style: TextStyle(color: Colors.white60)),
                trailing: IgnorePointer(
                  ignoring: !editable,
                  child: VynoraToggle(
                      value: ps.lyricBlur.value,
                      onChanged: (v) => ps.lyricBlur.value = v),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
