import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Stands in for the phone's video player.
class FakeVideoPlatform extends VideoPlayerPlatform {
  Duration duration = const Duration(seconds: 1);
  Size size = const Size(1080, 1920);
  double? volume;
  bool playing = false;
  bool looping = false;
  bool mixes = false;

  /// Every position asked for, in milliseconds.
  final seeks = <int>[];

  /// How far it had played each time it was sent elsewhere.
  final playedTo = <int>[];

  /// How long it takes to start playing after a seek, as on a real phone.
  Duration seekDelay = Duration.zero;
  DateTime? _playsFrom;
  int _target = 0;

  static DateTime _now() => TestWidgetsFlutterBinding.instance.clock.now();

  int get _position {
    final from = _playsFrom;
    if (from == null) return _target;
    final played = _now().difference(from).inMilliseconds;
    return _target + (played < 0 ? 0 : played);
  }

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => 1;

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: duration,
      size: size,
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
  Future<void> seekTo(int playerId, Duration position) async {
    playedTo.add(_position);
    seeks.add(_target = position.inMilliseconds);
    _playsFrom = _now().add(seekDelay);
  }

  @override
  Future<Duration> getPosition(int playerId) async =>
      Duration(milliseconds: _position);

  @override
  Future<void> dispose(int playerId) async {}

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
}
