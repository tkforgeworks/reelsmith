import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/app/theme.dart';
import 'package:reelsmith/home/clip_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../support/fake_video_platform.dart';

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
