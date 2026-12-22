import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';
import 'package:video_player/video_player.dart';

/// Plays a clip in a loop, muted until it's tapped. Shows the thumbnail until the
/// video is ready. Give it a key per file: it doesn't switch files itself.
class ClipPlayer extends StatefulWidget {
  const ClipPlayer({super.key, required this.video, this.thumbnail});

  final File video;
  final File? thumbnail;

  @override
  State<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<ClipPlayer> {
  late final _player = VideoPlayerController.file(
    widget.video,
    // Otherwise even a muted clip pauses the user's music.
    videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
  );
  bool _muted = true;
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
      await _player.setVolume(0);
      if (!mounted) return;
      setState(() => _ready = true);
      await _player.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _toggleSound() {
    setState(() => _muted = !_muted);
    unawaited(_player.setVolume(_muted ? 0 : 1));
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
            if (_ready) ...[
              VideoPlayer(_player),
              Semantics(
                button: true,
                label: _muted ? 'Turn sound on' : 'Turn sound off',
                onTap: _toggleSound,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleSound,
                ),
              ),
              Positioned(
                left: 8,
                bottom: 8,
                child: IgnorePointer(
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: context.colors.onSurface,
                    child: HeroIcon(
                      _muted ? HeroIcons.speakerXMark : HeroIcons.speakerWave,
                      size: 18,
                      color: context.colors.surface,
                    ),
                  ),
                ),
              ),
            ],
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
