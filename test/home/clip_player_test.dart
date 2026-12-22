import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/app/theme.dart';
import 'package:reelsmith/home/clip_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class FakeVideoPlatform extends VideoPlayerPlatform {
  double? volume;
  bool playing = false;
  bool looping = false;
  bool mixes = false;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => 1;

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(seconds: 1),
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
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Future<void> dispose(int playerId) async {}

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
}

void main() {
  testWidgets('a clip loops muted, and tapping it switches the sound', (
    tester,
  ) async {
    final platform = FakeVideoPlatform();
    VideoPlayerPlatform.instance = platform;
    await tester.pumpWidget(
      MaterialApp(
        theme: reelsmithTheme(),
        home: ClipPlayer(video: File('clip.mp4')),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(platform.playing, isTrue);
    expect(platform.looping, isTrue);
    expect(platform.volume, 0);
    expect(platform.mixes, isTrue, reason: "it mustn't pause other audio");

    await tester.tap(find.bySemanticsLabel('Turn sound on'));
    await tester.pump();
    expect(platform.volume, 1);

    await tester.tap(find.bySemanticsLabel('Turn sound off'));
    await tester.pump();
    expect(platform.volume, 0);

    await tester.pumpWidget(const SizedBox());
  });
}
