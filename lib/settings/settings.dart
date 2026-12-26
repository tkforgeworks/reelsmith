import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../clips/clip_database.dart' show ClipShape;
import '../clips/date_stamp.dart';

/// The user's choices.
@immutable
class Settings {
  const Settings({
    this.firstRunDone = false,
    this.shape = ClipShape.portrait,
    this.showStamp = true,
    this.stampFormat = StampFormat.dayMonthName,
    this.remind = true,
    this.remindAt = const TimeOfDay(hour: 19, minute: 30),
  });

  final bool firstRunDone;

  /// The shape for the first clip. Once there are clips, theirs counts
  /// instead (see `ClipLibrary.lockedShape`).
  final ClipShape shape;
  final bool showStamp;
  final StampFormat stampFormat;

  /// Whether to remind the user to film. Counts once the first run is done,
  /// which is where they agree to it.
  final bool remind;
  final TimeOfDay remindAt;

  /// The stamp for a clip of [day], or null when stamps are off.
  String? stampFor(DateTime day) =>
      showStamp ? stampText(day, stampFormat) : null;

  Settings copyWith({
    bool? firstRunDone,
    ClipShape? shape,
    bool? showStamp,
    StampFormat? stampFormat,
    bool? remind,
    TimeOfDay? remindAt,
  }) => Settings(
    firstRunDone: firstRunDone ?? this.firstRunDone,
    shape: shape ?? this.shape,
    showStamp: showStamp ?? this.showStamp,
    stampFormat: stampFormat ?? this.stampFormat,
    remind: remind ?? this.remind,
    remindAt: remindAt ?? this.remindAt,
  );
}

/// Holds the [Settings] and keeps them on the phone.
class SettingsStore extends ValueNotifier<Settings> {
  SettingsStore._(this._prefs, super.settings);

  final SharedPreferencesAsync _prefs;

  static const _firstRunDone = 'firstRunDone';
  static const _shape = 'shape';
  static const _showStamp = 'showStamp';
  static const _stampFormat = 'stampFormat';
  static const _remind = 'remind';

  /// In minutes after midnight.
  static const _remindAt = 'remindAt';

  static Future<SettingsStore> load() async {
    final prefs = SharedPreferencesAsync();
    const standard = Settings();
    final remindAt = await prefs.getInt(_remindAt);
    return SettingsStore._(
      prefs,
      Settings(
        firstRunDone:
            await prefs.getBool(_firstRunDone) ?? standard.firstRunDone,
        shape:
            ClipShape.values.asNameMap()[await prefs.getString(_shape)] ??
            standard.shape,
        showStamp: await prefs.getBool(_showStamp) ?? standard.showStamp,
        stampFormat:
            StampFormat.values.asNameMap()[await prefs.getString(
              _stampFormat,
            )] ??
            standard.stampFormat,
        remind: await prefs.getBool(_remind) ?? standard.remind,
        remindAt: remindAt == null
            ? standard.remindAt
            : TimeOfDay(hour: remindAt ~/ 60, minute: remindAt % 60),
      ),
    );
  }

  /// Applies [settings] at once, then writes them down.
  Future<void> save(Settings settings) async {
    value = settings;
    await _prefs.setBool(_firstRunDone, settings.firstRunDone);
    await _prefs.setString(_shape, settings.shape.name);
    await _prefs.setBool(_showStamp, settings.showStamp);
    await _prefs.setString(_stampFormat, settings.stampFormat.name);
    await _prefs.setBool(_remind, settings.remind);
    await _prefs.setInt(
      _remindAt,
      settings.remindAt.hour * 60 + settings.remindAt.minute,
    );
  }
}
