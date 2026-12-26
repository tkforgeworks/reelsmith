import 'dart:async';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../clips/clip_database.dart' show dayKey;
import '../clips/clip_store.dart';
import '../settings/settings.dart';

/// The daily reminder to film (android/.../Reminder.kt), over the
/// `reelsmith/reminder` channel. Android's side keeps the time and whether
/// today is filmed, so it works while the app is closed.
class Reminder {
  Reminder([this._channel = const MethodChannel('reelsmith/reminder')]) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'tapped') onTapped?.call();
    });
  }

  final MethodChannel _channel;

  /// Called when the reminder is tapped while the app is running. Ask
  /// [takeTap] what to do.
  void Function()? onTapped;

  /// Whether the user came from the reminder; true once per tap.
  Future<bool> takeTap() async =>
      await _channel.invokeMethod<bool>('takeTap') ?? false;

  /// Asks to show notifications, if needed. Returns whether that's allowed.
  Future<bool> allow() => Permission.notification.request().isGranted;

  Future<bool> isAllowed() => Permission.notification.isGranted;

  /// Keeps Android's side up to date with [settings] and the clips in
  /// [store], for as long as the app runs.
  void follow(SettingsStore settings, ClipStore store) {
    void set() {
      final value = settings.value;
      final at = value.remindAt;
      unawaited(
        _channel.invokeMethod<void>(
          'set',
          value.firstRunDone && value.remind ? at.hour * 60 + at.minute : null,
        ),
      );
    }

    settings.addListener(set);
    set();
    store.watchAll().listen(
      (library) {
        final today = dayKey(DateTime.now());
        unawaited(
          _channel.invokeMethod<void>(
            'setFilmed',
            library.byDay.containsKey(today) ? today : null,
          ),
        );
      },
      // The home screen shows this.
      onError: (_) {},
    );
  }
}
