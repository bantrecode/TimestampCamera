import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Inline player with play/pause and a seek bar for a local video file.
class VideoPlayerBox extends StatefulWidget {
  const VideoPlayerBox({super.key, required this.path});
  final String path;

  @override
  State<VideoPlayerBox> createState() => _VideoPlayerBoxState();
}

class _VideoPlayerBoxState extends State<VideoPlayerBox> {
  late final VideoPlayerController _c = VideoPlayerController.file(File(widget.path));
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _c.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _c.setLooping(true);
      _c.play();
    }).catchError((_) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const Center(child: Icon(Icons.broken_image, color: Colors.white54, size: 64));
    if (!_ready) return const Center(child: CircularProgressIndicator());
    return Stack(alignment: Alignment.bottomCenter, children: [
      Center(
        child: GestureDetector(
          onTap: () => setState(() => _c.value.isPlaying ? _c.pause() : _c.play()),
          child: AspectRatio(aspectRatio: _c.value.aspectRatio, child: VideoPlayer(_c)),
        ),
      ),
      ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: _c,
        builder: (context, v, _) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            IconButton(
              color: Colors.white,
              icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
              onPressed: () => v.isPlaying ? _c.pause() : _c.play(),
            ),
            Expanded(child: VideoProgressIndicator(_c, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 12))),
          ]),
        ),
      ),
    ]);
  }
}
