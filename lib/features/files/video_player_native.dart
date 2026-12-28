import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

// Android/iOS/macOS: ExoPlayer / AVPlayer. Relay podaje https (token w query i nagłówkach), tryb direct
// podaje file:// z native_media_io.
class VideoPlayerWidget extends StatefulWidget {
  final String videoUrl;
  final Map<String, String> headers;
  const VideoPlayerWidget({super.key, required this.videoUrl, required this.headers});
  @override
  State<VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<VideoPlayerWidget> {
  late final VideoPlayerController _ctrl;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final uri = Uri.parse(widget.videoUrl);
    _ctrl = uri.isScheme('file')
        ? VideoPlayerController.file(File.fromUri(uri))
        : VideoPlayerController.networkUrl(uri, httpHeaders: widget.headers);
    _start();
  }

  Future<void> _start() async {
    try {
      await _ctrl.initialize();
      if (!mounted) return;
      setState(() {});
      await _ctrl.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true); // nieobsługiwany kodek, brak sieci albo platforma bez playera
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() => _ctrl.value.isPlaying ? _ctrl.pause() : _ctrl.play();

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const Center(
          child: Text('This video cannot be played here. Download it to watch.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 14)));
    }
    if (!_ctrl.value.isInitialized) return const Center(child: CircularProgressIndicator());
    return GestureDetector(
      onTap: _toggle,
      child: Stack(alignment: Alignment.center, children: [
        Center(child: AspectRatio(aspectRatio: _ctrl.value.aspectRatio, child: VideoPlayer(_ctrl))),
        ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: _ctrl,
          builder: (_, v, __) => v.isPlaying
              ? const SizedBox.shrink()
              : const Icon(Icons.play_circle_fill, size: 72, color: Colors.white70),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
              child: VideoProgressIndicator(_ctrl, allowScrubbing: true, padding: const EdgeInsets.all(16))),
        ),
      ]),
    );
  }
}
