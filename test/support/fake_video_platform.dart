import 'package:flutter/material.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Stands in for the phone's video player.
class FakeVideoPlatform extends VideoPlayerPlatform {
  Duration duration = const Duration(seconds: 1);
  double? volume;
  bool playing = false;
  bool looping = false;
  bool mixes = false;

  /// Every position asked for, in milliseconds.
  final seeks = <int>[];

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => 1;

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: duration,
      size: const Size(1080, 1920),
    ),
  );

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async =>
      mixes = mixWithOthers;

  @override
  Future<void> setLooping(int playerId, bool looping) async =>
      this.looping = looping;

  @override
  Future<void> setVolume(int playerId, double volume) async =>
      this.volume = volume;

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> play(int playerId) async => playing = true;

  @override
  Future<void> pause(int playerId) async => playing = false;

  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      seeks.add(position.inMilliseconds);

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Future<void> dispose(int playerId) async {}

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
}
