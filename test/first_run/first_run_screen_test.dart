import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/clips/clip_database.dart' show ClipShape;
import 'package:reelsmith/first_run/first_run_screen.dart';
import 'package:reelsmith/main.dart';
import 'package:reelsmith/settings/settings.dart';

import '../support/fake_reminder.dart';
import '../support/settings.dart';

void main() {
  late SettingsStore settings;
  late int asked;
  late FakeReminder reminder;

  setUp(() async {
    settings = await loadSettings();
    asked = 0;
    reminder = FakeReminder();
  });

  Future<void> open(
    WidgetTester tester, {
    ClipShape? locked,
    Size size = const Size(390, 844),
    Exception? refusal,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ReelsmithApp(
        settings: settings,
        firstRun: (_) => FirstRunScreen(
          settings: settings,
          reminder: reminder,
          lockedShape: () async => locked,
          askPermissions: () async {
            asked++;
            if (refusal != null) throw refusal;
          },
          now: () => DateTime(2026, 12, 3),
        ),
        home: (_) => const Text('calendar'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('sets the shape, explains the permissions, then starts', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Next');
    await tap(tester, 'Landscape');
    await tap(tester, 'Next');
    expect(asked, 0, reason: 'the reasons come first');
    expect(find.text('Microphone'), findsOneWidget);

    await tap(tester, 'Allow and start');
    expect(asked, 1);
    expect(find.text('calendar'), findsOneWidget);
    expect(settings.value.shape, ClipShape.landscape);
    expect(reminder.asked, 1);
    expect(settings.value.remind, isTrue);

    settings = await loadSettings(keep: true);
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(find.text('calendar'), findsOneWidget);
  });

  testWidgets('skipping starts with the standard choices, unasked', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Skip');
    expect(find.text('calendar'), findsOneWidget);
    expect(asked, 0);
    expect(settings.value.shape, ClipShape.portrait);
    expect(reminder.asked, 0);
    expect(settings.value.remind, isFalse);
  });

  testWidgets('without the reminder, notifications aren’t asked for', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Next');
    await tester.ensureVisible(find.text('Remind me to film'));
    await tap(tester, 'Remind me to film');
    await tap(tester, 'Next');
    expect(find.text('Notifications'), findsNothing);
    await tap(tester, 'Allow and start');
    expect(asked, 1);
    expect(reminder.asked, 0);
  });

  testWidgets('refused notifications turn the reminder off', (tester) async {
    reminder.allowed = false;
    await open(tester);
    await tap(tester, 'Next');
    await tap(tester, 'Next');
    await tap(tester, 'Allow and start');
    expect(find.text('calendar'), findsOneWidget);
    expect(settings.value.remind, isFalse);
  });

  testWidgets('a problem while asking doesn’t block the app', (tester) async {
    await open(tester, refusal: Exception('no'));
    await tap(tester, 'Next');
    await tap(tester, 'Next');
    await tap(tester, 'Allow and start');
    expect(find.text('calendar'), findsOneWidget);
  });

  testWidgets('with clips already there, their shape can’t be changed', (
    tester,
  ) async {
    await open(tester, locked: ClipShape.portrait);
    await tap(tester, 'Next');
    expect(find.text('Portrait\n9:16'), findsOneWidget);
    expect(find.text('Landscape'), findsNothing);
  });

  testWidgets('the back gesture goes back a page', (tester) async {
    await open(tester);
    await tap(tester, 'Next');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('One second a day, every day.'), findsOneWidget);
  });

  for (final size in [const Size(320, 568), const Size(844, 390)]) {
    testWidgets('fits $size with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, size: size);
      await tap(tester, 'Next');
      await tap(tester, 'Next');
      expect(tester.takeException(), isNull);
    });
  }
}
