import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/app/theme.dart';
import 'package:reelsmith/clips/clip_database.dart' show ClipShape;
import 'package:reelsmith/clips/date_stamp.dart';
import 'package:reelsmith/settings/settings.dart';
import 'package:reelsmith/settings/settings_screen.dart';

import '../support/settings.dart';

void main() {
  final today = DateTime(2026, 12, 3);

  test('choices are still there after a restart', () async {
    final settings = await loadSettings();
    expect(settings.value.firstRunDone, isFalse);
    expect(settings.value.stampFor(today), '03 DEC 26');

    await settings.save(
      const Settings(
        firstRunDone: true,
        shape: ClipShape.landscape,
        showStamp: false,
        stampFormat: StampFormat.monthFirstDashes,
      ),
    );
    final again = (await loadSettings(keep: true)).value;
    expect(again.firstRunDone, isTrue);
    expect(again.shape, ClipShape.landscape);
    expect(again.stampFormat, StampFormat.monthFirstDashes);
    expect(again.stampFor(today), isNull);
  });

  Future<SettingsStore> open(WidgetTester tester, {Size? size}) async {
    tester.view.physicalSize = size ?? const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = await loadSettings();
    await tester.pumpWidget(
      MaterialApp(
        theme: reelsmithTheme(),
        home: SettingsScreen(
          settings: settings,
          lockedShape: null,
          today: today,
          version: '0.1.0',
        ),
      ),
    );
    return settings;
  }

  testWidgets('the date format is picked from examples', (tester) async {
    final settings = await open(tester);
    await tester.tap(find.text('Format'));
    await tester.pumpAndSettle();
    expect(find.text('12-03-26'), findsOneWidget);
    await tester.tap(find.text('12/03/26'));
    await tester.pumpAndSettle();
    expect(settings.value.stampFor(today), '12/03/26');
    expect(find.text('12/03/26'), findsOneWidget);
  });

  testWidgets('the stamp can be turned off', (tester) async {
    final settings = await open(tester);
    await tester.tap(find.text('Show the date on clips'));
    await tester.pumpAndSettle();
    expect(settings.value.stampFor(today), isNull);

    await tester.tap(find.text('Format'));
    await tester.pumpAndSettle();
    expect(find.text('Date format'), findsNothing);
  });

  testWidgets('About leads to the privacy policy', (tester) async {
    await open(tester);
    await tester.tap(find.text('About Reelsmith'));
    await tester.pumpAndSettle();
    expect(find.text('VERSION 0.1.0'), findsOneWidget);
    await tester.ensureVisible(find.text('Privacy policy'));
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.text('Your clips stay with you'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 568));
    await tester.scrollUntilVisible(find.text('Open-source licenses'), 100);
    expect(tester.takeException(), isNull);
  });
}
