import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/app/theme.dart';
import 'package:reelsmith/capture/pick_second_screen.dart';
import 'package:reelsmith/clips/clip_database.dart' show ClipShape;
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../support/fake_video_platform.dart';

/// A one-pixel picture.
final _pixel = MemoryImage(
  base64Decode('R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7'),
);

void main() {
  Future<void> open(WidgetTester tester, FrameReader readFrame) async {
    VideoPlayerPlatform.instance = FakeVideoPlatform()
      ..duration = const Duration(milliseconds: 12300);
    await tester.pumpWidget(
      MaterialApp(
        theme: reelsmithTheme(),
        home: PickSecondScreen(
          video: File('video.mp4'),
          durationMs: 12300,
          day: DateTime(2026, 12, 17),
          shape: ClipShape.portrait,
          readFrame: readFrame,
          onSave: (_) async => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the strip fills with quick frames before exact ones', (
    tester,
  ) async {
    final asked = <bool>[];
    await open(tester, (_, {required exact}) async {
      asked.add(exact);
      return _pixel;
    });

    expect(asked.take(13), everyElement(isFalse));
    expect(asked.skip(13), isNotEmpty);
    expect(asked.skip(13), everyElement(isTrue));
    expect(find.textContaining('couldn’t be loaded'), findsNothing);
  });

  testWidgets('a strip that stays empty says why, and picking still works', (
    tester,
  ) async {
    await open(
      tester,
      (_, {required exact}) async =>
          throw PlatformException(code: 'THUMBNAIL', message: 'no frame'),
    );

    expect(find.textContaining('no frame'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('A little later'));
    await tester.tap(find.byTooltip('A little later'));
    await tester.pump();
    expect(find.text('START 0:05.7'), findsOneWidget);
  });
}
