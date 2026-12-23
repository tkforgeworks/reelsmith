import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart'
    show BooleanExpressionOperators, DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Clip;
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/app/theme.dart';
import 'package:reelsmith/capture/capture.dart';
import 'package:reelsmith/clips/clip_database.dart';
import 'package:reelsmith/clips/clip_store.dart';
import 'package:reelsmith/clips/gallery.dart';
import 'package:reelsmith/home/home_screen.dart';
import 'package:reelsmith/reel/reel_maker.dart';
import 'package:reelsmith/settings/settings.dart';
import 'package:reelsmith/video/video_engine.dart';

import '../support/fake_reminder.dart';
import '../support/settings.dart';

class FakeGallery implements Gallery {
  @override
  Future<String> saveVideo({
    required String path,
    required String name,
    String album = Gallery.clipsAlbum,
  }) async => 'content://$name';

  @override
  Future<bool> delete({required String uri, required String name}) async =>
      true;

  @override
  Future<bool> exists(String uri) async => true;
}

/// Keeps rows only: real file work can't finish on a widget test's clock.
class RowStore extends ClipStore {
  RowStore(this.db)
    : super(
        db: db,
        folder: Directory('nowhere'),
        gallery: FakeGallery(),
        engine: const VideoEngine(),
      );

  final ClipDatabase db;

  @override
  Future<List<String>> delete(DateTime day, ClipShape shape) async {
    await (db.delete(
          db.clips,
        )..where((c) => c.day.equals(dayKey(day)) & c.shape.equalsValue(shape)))
        .go();
    return const [];
  }
}

/// Records what it was asked for and stores a row for it.
class FakeCapture implements Capture {
  FakeCapture(this.db);

  final ClipDatabase db;
  final asked = <(String, ClipSource)>[];
  ClipShape? shape;
  bool backsOut = false;

  /// Keeps the camera open until completed.
  Completer<void>? open;

  @override
  Future<void> film(
    BuildContext context, {
    required DateTime day,
    required ClipShape shape,
  }) {
    this.shape = shape;
    return _add(day, ClipSource.camera);
  }

  @override
  Future<void> import(
    BuildContext context, {
    required DateTime day,
    required ClipShape shape,
  }) => _add(day, ClipSource.gallery);

  Future<void> _add(DateTime day, ClipSource source) async {
    asked.add((dayKey(day), source));
    await open?.future;
    if (backsOut) return;
    final clip = testClip(
      day,
      source: source,
      filmedAt: day.add(const Duration(hours: 16, minutes: 42)),
    );
    await db.into(db.clips).insertOnConflictUpdate(clip);
  }
}

Clip testClip(
  DateTime day, {
  ClipSource source = ClipSource.camera,
  DateTime? filmedAt,
}) => Clip(
  day: dayKey(day),
  shape: ClipShape.portrait,
  fileName: '${dayKey(day)}.mp4',
  source: source,
  filmedAt: filmedAt?.toIso8601String(),
  galleryUri: 'content://${dayKey(day)}',
  createdAt: '2026-12-01T00:00:00.000Z',
  updatedAt: '2026-12-01T00:00:00.000Z',
);

void main() {
  late ClipDatabase db;
  late FakeCapture capture;
  late DateTime now;
  late SettingsStore settings;
  late FakeReminder reminder;

  final today = DateTime(2026, 12, 20);

  setUp(() async {
    settings = await loadSettings();
    reminder = FakeReminder();
    db = ClipDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    capture = FakeCapture(db);
    now = DateTime(2026, 12, 20, 16, 42);
  });

  tearDown(() => db.close());

  Future<void> open(
    WidgetTester tester, {
    List<DateTime> filmed = const [],
    bool showChecks = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final day in filmed) {
      await db
          .into(db.clips)
          .insert(testClip(day, filmedAt: day.add(const Duration(hours: 9))));
    }
    final store = RowStore(db);
    await tester.pumpWidget(
      MaterialApp(
        theme: reelsmithTheme(),
        home: HomeScreen(
          store: store,
          capture: capture,
          reelMaker: ReelMaker(
            store: store,
            engine: const VideoEngine(),
            gallery: FakeGallery(),
            folder: Directory('nowhere'),
            keepScreenOn: (_) async {},
          ),
          settings: settings,
          reminder: reminder,
          version: '0.1.0',
          showChecks: showChecks,
          now: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder day(String label) => find.bySemanticsLabel(label);

  testWidgets('with no clips, asks for the first one', (tester) async {
    await open(tester);

    expect(find.text('Film your first second'), findsOneWidget);
    expect(find.text('2026 · 0 OF 20 DAYS'), findsOneWidget);
    expect(find.text('Film today'), findsOneWidget);
  });

  testWidgets('shows filmed, missed and today, and counts the month', (
    tester,
  ) async {
    await open(
      tester,
      filmed: [
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 18),
        DateTime(2026, 12, 19),
      ],
    );

    expect(find.text('December'), findsOneWidget);
    expect(find.text('2026 · 2 OF 20 DAYS'), findsOneWidget);
    expect(day('19 December, filmed'), findsOneWidget);
    expect(day('17 December, no clip'), findsOneWidget);
    expect(day('20 December, today, no clip'), findsOneWidget);
    expect(day('21 December'), findsOneWidget);
    expect(find.text('Today isn’t filmed yet'), findsOneWidget);
  });

  testWidgets('filming today fills it in and hides the button', (tester) async {
    await open(tester, filmed: [DateTime(2026, 12, 19)]);

    await tester.tap(find.text('Film today'));
    await tester.pumpAndSettle();

    expect(capture.asked, [('2026-12-20', ClipSource.camera)]);
    expect(find.text('Filmed 4:42 PM. Tap to see it.'), findsOneWidget);
    expect(find.text('Film today'), findsNothing);
  });

  testWidgets('an empty past day takes a video from the gallery', (
    tester,
  ) async {
    await open(tester, filmed: [DateTime(2026, 12, 16)]);

    await tester.tap(day('17 December, no clip'));
    await tester.pumpAndSettle();
    expect(find.text('No clip for this day'), findsOneWidget);
    expect(find.text('Thursday 17 December.'), findsOneWidget);

    await tester.tap(find.text('Add clip for this day'));
    await tester.pumpAndSettle();
    expect(capture.asked, [('2026-12-17', ClipSource.gallery)]);
    expect(day('17 December, filmed'), findsOneWidget);
    expect(find.text('Film today'), findsOneWidget);
  });

  testWidgets('backing out of the camera changes nothing', (tester) async {
    capture.backsOut = true;
    await open(tester);

    await tester.tap(find.text('Film today'));
    await tester.pumpAndSettle();

    expect(capture.asked, hasLength(1));
    expect(find.text('Film today'), findsOneWidget);
  });

  testWidgets('future days and the next month are out of reach', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(day('21 December'));
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();

    expect(find.text('December'), findsOneWidget);
    expect(find.text('Add clip for this day'), findsNothing);
  });

  testWidgets('an earlier month counts all its days', (tester) async {
    await open(tester, filmed: [DateTime(2026, 11, 30)]);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    expect(find.text('November'), findsOneWidget);
    expect(find.text('2026 · 1 OF 30 DAYS'), findsOneWidget);
    expect(day('30 November, filmed'), findsOneWidget);
  });

  testWidgets('the arrows in the day view move between days', (tester) async {
    await open(
      tester,
      filmed: [DateTime(2026, 12, 18), DateTime(2026, 12, 19)],
    );

    await tester.tap(day('19 December, filmed'));
    await tester.pumpAndSettle();
    expect(find.text('SATURDAY 19 DECEMBER'), findsOneWidget);
    expect(find.text('Filmed 9:00 AM'), findsOneWidget);
    expect(find.text('Replace'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.text('FRIDAY 18 DECEMBER'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.text('THURSDAY 17 DECEMBER'), findsOneWidget);
    expect(find.text('Replace'), findsNothing);
  });

  testWidgets(
    'a past day is replaced from the gallery, today by filming again',
    (tester) async {
      await open(tester, filmed: [DateTime(2026, 12, 19)]);

      await tester.tap(day('19 December, filmed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();

      expect(capture.asked, [('2026-12-19', ClipSource.gallery)]);
      expect(find.text('Replace'), findsNothing);

      await tester.tap(find.text('Film today'));
      await tester.pumpAndSettle();
      await tester.tap(day('20 December, today, filmed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();
      expect(capture.asked.skip(1), [
        ('2026-12-20', ClipSource.camera),
        ('2026-12-20', ClipSource.camera),
      ]);
    },
  );

  testWidgets('deleting asks first, then empties the day', (tester) async {
    await open(
      tester,
      filmed: [DateTime(2026, 12, 18), DateTime(2026, 12, 19)],
    );

    await tester.tap(day('19 December, filmed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this clip?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Replace'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(find.text('Replace'), findsNothing);
    expect(day('19 December, no clip'), findsOneWidget);
    expect(day('18 December, filmed'), findsOneWidget);
  });

  testWidgets('moves to the new day when reopened after midnight', (
    tester,
  ) async {
    await open(tester, filmed: [today]);
    expect(find.text('Film today'), findsNothing);

    now = DateTime(2026, 12, 21, 8);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(day('21 December, today, no clip'), findsOneWidget);
    expect(find.text('Film today'), findsOneWidget);
  });

  testWidgets('phone checks are in the menu only when asked for', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Make a video'), findsOneWidget);
    expect(find.text('Phone checks'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await open(tester, showChecks: true);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Phone checks'), findsOneWidget);
  });

  testWidgets('the shape is free until the first clip, then follows it', (
    tester,
  ) async {
    Future<void> openSettings() async {
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
    }

    await open(tester);
    await openSettings();
    await tester.tap(find.text('Landscape'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Film today'));
    await tester.pumpAndSettle();
    expect(capture.shape, ClipShape.landscape);

    // FakeCapture stored a portrait clip, which now decides.
    await openSettings();
    expect(find.text('Portrait\n9:16'), findsOneWidget);
    expect(find.text('Landscape'), findsNothing);
  });

  testWidgets('opening the app from the reminder films today', (tester) async {
    reminder.tapped = true;
    await open(tester, filmed: [DateTime(2026, 12, 19)]);
    expect(capture.asked, [('2026-12-20', ClipSource.camera)]);
  });

  testWidgets('a tapped reminder films the new day after midnight', (
    tester,
  ) async {
    await open(tester, filmed: [today]);
    now = DateTime(2026, 12, 21, 19, 30);
    reminder.tapped = true;
    reminder.onTapped!();
    await tester.pumpAndSettle();
    expect(capture.asked, [('2026-12-21', ClipSource.camera)]);

    // Today has its clip now.
    reminder.tapped = true;
    reminder.onTapped!();
    await tester.pumpAndSettle();
    expect(capture.asked, hasLength(1));
  });

  testWidgets('a tapped reminder doesn’t interrupt filming', (tester) async {
    capture.open = Completer();
    await open(tester);
    await tester.tap(find.text('Film today'));
    await tester.pumpAndSettle();
    reminder.tapped = true;
    reminder.onTapped!();
    await tester.pumpAndSettle();
    expect(capture.asked, hasLength(1));
    capture.open!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a video can be made of the clips on the calendar', (
    tester,
  ) async {
    await open(
      tester,
      filmed: [DateTime(2026, 12, 18), DateTime(2026, 12, 19)],
    );

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make a video'));
    await tester.pumpAndSettle();

    expect(find.text('Make a 2-second video'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    await open(tester, filmed: [DateTime(2026, 12, 19)]);
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.ensureVisible(day('19 December, filmed'));
    await tester.tap(day('19 December, filmed'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
