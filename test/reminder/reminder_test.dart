import 'dart:async';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/clips/clip_database.dart';
import 'package:reelsmith/clips/clip_store.dart';
import 'package:reelsmith/reminder/reminder.dart';

import '../support/clips.dart';
import '../support/settings.dart';

class FakeStore implements ClipStore {
  final changes = StreamController<ClipLibrary>();

  @override
  Stream<ClipLibrary> watchAll() => changes.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('reelsmith/reminder');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<(String, Object?)> sent;

  setUp(() {
    sent = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent.add((call.method, call.arguments));
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'Android hears the time, but not before the first run is done',
    () async {
      final settings = await loadSettings();
      Reminder().follow(settings, FakeStore());
      expect(sent, [('set', null)]);

      await settings.save(settings.value.copyWith(firstRunDone: true));
      expect(sent.last, ('set', 19 * 60 + 30));
      await settings.save(
        settings.value.copyWith(remindAt: const TimeOfDay(hour: 8, minute: 5)),
      );
      expect(sent.last, ('set', 485));
      await settings.save(settings.value.copyWith(remind: false));
      expect(sent.last, ('set', null));
    },
  );

  test('Android hears whether today is filmed', () async {
    final store = FakeStore();
    Reminder().follow(await loadSettings(), store);
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    sent.clear();

    for (final days in [
      [yesterday],
      [yesterday, today],
      [yesterday],
    ]) {
      store.changes.add(ClipLibrary(clipsOn(days).values.toList()));
      await pumpEventQueue();
    }
    expect(sent, [
      ('setFilmed', null),
      ('setFilmed', dayKey(today)),
      ('setFilmed', null),
    ]);
  });

  test('a tap while the app runs is passed on', () async {
    var taps = 0;
    Reminder().onTapped = () => taps++;
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('tapped')),
      (_) {},
    );
    expect(taps, 1);
  });
}
