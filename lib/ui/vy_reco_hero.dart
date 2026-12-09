import 'dart:async';
import 'package:flutter/material.dart';
import 'vy_glass.dart';
import 'vy_icons.dart';
import 'vy_reco.dart';

/// Kartu besar untuk Beranda: lagu rekomendasi/tren yang berganti sendiri tiap beberapa detik.
class VyRecoHero extends StatefulWidget {
  const VyRecoHero({
    super.key,
    required this.songs,
    required this.onPlay,
    this.label = 'Sedang tren',
    this.interval = const Duration(seconds: 4),
  });

  final List<VySong> songs;
  final void Function(VySong song) onPlay;
  final String label;
  final Duration interval;

  @override
  State<VyRecoHero> createState() => _VyRecoHeroState();
}

class _VyRecoHeroState extends State<VyRecoHero> {
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(widget.interval, (_) {
      if (!mounted || widget.songs.length < 2) return;
      setState(() => _i = (_i + 1) % widget.songs.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.songs.isEmpty) return const SizedBox.shrink();
    final s = widget.songs[_i % widget.songs.length];
    return GestureDetector(
      onTap: () => widget.onPlay(s),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: SizedBox(
          height: 200,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 700),
                child: s.artUrl == null
                    ? Container(key: ValueKey(s.id), color: const Color(0xFF1A2420))
                    : Image.network(s.artUrl!, key: ValueKey(s.id), fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(color: const Color(0xFF1A2420))),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xD9000000)],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Row(
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        child: Column(
                          key: ValueKey('t${s.id}'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(widget.label.toUpperCase(),
                                style: const TextStyle(
                                    color: Color(0xCCFFFFFF), fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(s.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                            Text(s.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 14)),
                          ],
                        ),
                      ),
                    ),
                    VyGlass(
                      radius: 26,
                      blur: 16,
                      child: const SizedBox(width: 52, height: 52, child: Center(child: VyIcon('play', size: 24))),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
