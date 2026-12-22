import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:video_player/video_player.dart';

/// Plays a clip in a loop, with its sound. Shows the thumbnail until the
/// video is ready. Give it a key per file: it doesn't switch files itself.
class ClipPlayer extends StatefulWidget {
  const ClipPlayer({super.key, required this.video, this.thumbnail});

  final File video;
  final File? thumbnail;

  @override
  State<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<ClipPlayer> {
  late final _player = VideoPlayerController.file(widget.video);
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await _player.initialize();
      await _player.setLooping(true);
      if (!mounted) return;
      setState(() => _ready = true);
      await _player.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thumbnail = widget.thumbnail;
    return ClipRRect(
      borderRadius: BorderRadius.circular(ForgeRadii.card),
      child: ColoredBox(
        color: context.colors.surfaceContainer,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (thumbnail != null)
              Image.file(
                thumbnail,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            if (_ready) VideoPlayer(_player),
            Positioned(
              left: 8,
              top: 8,
              child: _Chip(_failed ? 'CAN’T PLAY THIS CLIP' : 'LOOPING · 1 S'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: context.colors.onSurface,
      borderRadius: BorderRadius.circular(ForgeRadii.tag),
    ),
    child: Text(
      text,
      style: ForgeType.mono(
        size: 11,
        letterSpacing: 0,
        color: context.colors.surface,
      ),
    ),
  );
}
