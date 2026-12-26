import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';
import 'package:video_player/video_player.dart';

/// Shows the finished video, with sound. A tap plays or pauses it.
class ReelPlayer extends StatefulWidget {
  const ReelPlayer({super.key, required this.video, required this.aspectRatio});

  final File video;

  /// Width by height, so the space is right before the video has loaded.
  final double aspectRatio;

  @override
  State<ReelPlayer> createState() => _ReelPlayerState();
}

class _ReelPlayerState extends State<ReelPlayer> {
  late final _player = VideoPlayerController.file(widget.video);
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _player.initialize().catchError((Object _) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: widget.aspectRatio,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(ForgeRadii.card),
      child: ColoredBox(
        color: context.colors.surfaceContainer,
        child: _failed
            ? const Center(child: Text('Can’t play this video here'))
            : ValueListenableBuilder(
                valueListenable: _player,
                builder: (context, value, _) => value.isInitialized
                    ? _loaded(context, value.isPlaying)
                    : const SizedBox.expand(),
              ),
      ),
    ),
  );

  Widget _loaded(BuildContext context, bool playing) {
    void toggle() => unawaited(playing ? _player.pause() : _player.play());
    return Semantics(
      button: true,
      label: playing ? 'Pause' : 'Play',
      onTap: toggle,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: toggle,
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoPlayer(_player),
            if (!playing)
              Center(
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: context.colors.inverseSurface,
                  child: HeroIcon(
                    HeroIcons.play,
                    style: HeroIconStyle.solid,
                    size: 28,
                    color: context.colors.onInverseSurface,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
