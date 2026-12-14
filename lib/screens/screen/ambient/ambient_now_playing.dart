import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:streambeats/services/audio_service_initializer.dart';

/// Lagu yang sedang diputar (cover, judul, artis) untuk Ambient Mode.
/// Hanya MEMBACA dari pemutar yang sama; tidak memutar apa pun.
class AmbientNowPlaying extends StatefulWidget {
  final Color color;
  const AmbientNowPlaying({super.key, this.color = Colors.white});
  @override
  State<AmbientNowPlaying> createState() => _AmbientNowPlayingState();
}

class _AmbientNowPlayingState extends State<AmbientNowPlaying> {
  StreamSubscription<MediaItem?>? _itemSub;
  StreamSubscription<bool>? _playSub;
  MediaItem? _item;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    PlayerInitializer().getStreamBeatsMusicPlayer().then((p) {
      if (!mounted) return;
      setState(() {
        _item = p.mediaItem.valueOrNull;
        _playing = p.engine.playing;
      });
      _itemSub = p.mediaItem.listen((m) {
        if (mounted) setState(() => _item = m);
      });
      _playSub = p.engine.playingStream.listen((v) {
        if (mounted) setState(() => _playing = v);
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _itemSub?.cancel();
    _playSub?.cancel();
    super.dispose();
  }

  Widget _cover(Uri? uri) {
    final ph = Container(
      color: Colors.white.withValues(alpha: 0.1),
      child: Icon(Icons.music_note_rounded,
          color: widget.color.withValues(alpha: 0.7)),
    );
    if (uri == null) return ph;
    try {
      if (uri.scheme == 'file') {
        return Image.file(File(uri.toFilePath()),
            fit: BoxFit.cover, cacheWidth: 160, errorBuilder: (_, __, ___) => ph);
      }
      if (uri.scheme == 'http' || uri.scheme == 'https') {
        return Image.network(uri.toString(),
            fit: BoxFit.cover, cacheWidth: 160, errorBuilder: (_, __, ___) => ph);
      }
    } catch (_) {}
    return ph;
  }

  @override
  Widget build(BuildContext context) {
    final it = _item;
    if (it == null) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 48, height: 48, child: _cover(it.artUri)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: widget.color,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.none)),
                if ((it.artist ?? '').isNotEmpty)
                  Text(it.artist!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: widget.color.withValues(alpha: 0.65),
                          fontSize: 13,
                          decoration: TextDecoration.none)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(_playing ? Icons.graphic_eq_rounded : Icons.pause_rounded,
              size: 20, color: widget.color.withValues(alpha: 0.8)),
        ],
      ),
    );
  }
}
