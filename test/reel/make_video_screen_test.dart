import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' hide Clip;
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/app/theme.dart';
import 'package:reelsmith/clips/clip_database.dart';
import 'package:reelsmith/reel/make_video_screen.dart';
import 'package:reelsmith/reel/reel_joiner.dart';
import 'package:reelsmith/reel/reel_maker.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../support/clips.dart';
import '../support/fake_video_platform.dart';

/// Makes a video when the test says so.
class FakeMaker implements ReelMaker {
  List<String>? asked;
  late void Function(double) onProgress;
  late void Function() onSaving;
  late Completer<Reel> _done;
  int cancels = 0;
  bool _busy = false;

  void finish({int seconds = 3, int missing = 0, bool inGallery = true}) {
    _busy = false;
    _done.complete(
      Reel(
        file: File('reel.mp4'),
        seconds: seconds,
        missing: missing,
        inGallery: inGallery,
      ),
    );
  }

  void fail(Object error) {
    _busy = false;
    _done.completeError(error);
  }

  @override
  Future<Reel> make(
    List<Clip> clips, {
    void Function(double progress)? onProgress,
    void Function()? onSaving,
  }) {
    asked = [for (final clip in clips) clip.day];
    this.onProgress = onProgress!;
    this.onSaving = onSaving!;
    _busy = true;
    return (_done = Completer<Reel>()).future;
  }

  @override
  Future<void> cancel() async {
    if (!_busy) return;
    cancels++;
    fail(const ReelCancelled());
  }

  @override
  Future<void> discard() async {}

  @override
  Directory get folder => Directory('nowhere');
}

void main() {
  late FakeMaker maker;
  late List<String> shared;

  final filmed = [
    DateTime(2026, 11, 30),
    DateTime(2026, 12, 17),
    DateTime(2026, 12, 19),
  ];

  setUp(() {
    maker = FakeMaker();
    shared = [];
    VideoPlayerPlatform.instance = FakeVideoPlatform();
  });

  Future<void> open(
    WidgetTester tester, {
    List<DateTime>? days,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: reelsmithTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MakeVideoScreen(
                  maker: maker,
                  clips: clipsOn(days ?? filmed),
                  shape: ClipShape.portrait,
                  today: DateTime(2026, 12, 20),
                  share: (path) async => shared.add(path),
                ),
              ),
            ),
            child: const Text('Home'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// Starts a video. Its bar moves until there is progress to show, so this
  /// can't wait for it to settle.
  Future<void> make(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('makes a video of the chosen days', (tester) async {
    await open(tester);
    expect(find.text('3 days, about 3 seconds of video'), findsOneWidget);
    expect(
      find.text('30 November to 20 December. 18 empty days are skipped.'),
      findsOneWidget,
    );

    await tap(tester, 'This month');
    expect(find.text('2 days, about 2 seconds of video'), findsOneWidget);

    await make(tester, 'Make a 2-second video');
    expect(maker.asked, ['2026-12-17', '2026-12-19']);
  });

  testWidgets('shows which day it is at, then the finished video', (
    tester,
  ) async {
    await open(tester);
    await make(tester, 'Make a 3-second video');
    expect(find.text('DAY 1 OF 3'), findsOneWidget);

    maker.onProgress(0.7);
    await tester.pumpAndSettle();
    expect(find.text('DAY 3 OF 3'), findsOneWidget);
    expect(find.text('70%'), findsOneWidget);

    maker.onProgress(1);
    await tester.pumpAndSettle();
    expect(find.text('DAY 3 OF 3'), findsOneWidget);

    maker.onSaving();
    await tester.pump();
    expect(find.text('SAVING TO YOUR GALLERY'), findsOneWidget);

    maker.finish();
    await tester.pumpAndSettle();
    expect(find.text('Saved to your gallery'), findsOneWidget);

    await tap(tester, 'Share');
    expect(shared, ['reel.mp4']);
    await tap(tester, 'Done');
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('says when days were left out or the gallery refused it', (
    tester,
  ) async {
    await open(tester);
    await make(tester, 'Make a 3-second video');
    maker.finish(seconds: 2, missing: 1, inGallery: false);
    await tester.pumpAndSettle();

    expect(find.textContaining('1 day was skipped'), findsOneWidget);
    expect(find.textContaining('Not saved to your gallery'), findsOneWidget);
  });

  testWidgets('Cancel and Back stop it and go back to choosing', (
    tester,
  ) async {
    await open(tester);
    await make(tester, 'Make a 3-second video');
    await tap(tester, 'Cancel');
    expect(maker.cancels, 1);
    expect(find.text('Make a 3-second video'), findsOneWidget);

    await make(tester, 'Make a 3-second video');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(maker.cancels, 2);
    expect(find.text('Make a 3-second video'), findsOneWidget);
  });

  testWidgets('a failure is shown and can be tried again', (tester) async {
    await open(tester);
    await make(tester, 'Make a 3-second video');
    maker.fail(Exception('no space'));
    await tester.pumpAndSettle();

    expect(find.textContaining('no space'), findsOneWidget);
    await make(tester, 'Make a 3-second video');
    expect(find.text('DAY 1 OF 3'), findsOneWidget);
    maker.finish();
    await tester.pumpAndSettle();
  });

  testWidgets('custom days are picked by their first and last day', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Custom');
    expect(find.text('Choose the first day'), findsOneWidget);

    Future<void> tapDay(String label) async {
      final day = find.bySemanticsLabel(label);
      await tester.scrollUntilVisible(
        day,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(day);
      await tester.pumpAndSettle();
    }

    await tapDay('17 December 2026, filmed');
    expect(find.text('Choose the last day'), findsOneWidget);
    // An earlier day starts over.
    await tapDay('16 December 2026, no clip');
    expect(find.text('Choose the last day'), findsOneWidget);
    await tapDay('18 December 2026, no clip');
    expect(find.text('3 days, 1 with clips · about 1 second'), findsOneWidget);

    await tap(tester, 'Done');
    expect(find.text('1 day, about 1 second of video'), findsOneWidget);
    await make(tester, 'Make a 1-second video');
    expect(maker.asked, ['2026-12-17']);
    maker.finish(seconds: 1);
    await tester.pumpAndSettle();
  });

  testWidgets('closing the calendar keeps the earlier choice', (tester) async {
    await open(tester);
    await tap(tester, 'Custom');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('3 days, about 3 seconds of video'), findsOneWidget);
  });

  testWidgets('without clips there is nothing to make', (tester) async {
    await open(tester, days: []);
    expect(find.text('No clips in these days'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Make a video'));
    expect(maker.asked, isNull);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 568));
    await tester.ensureVisible(find.text('Custom'));
    await tap(tester, 'Custom');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await make(tester, 'Make a 3-second video');
    maker.finish();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
