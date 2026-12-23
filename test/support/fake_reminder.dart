import 'package:reelsmith/clips/clip_store.dart';
import 'package:reelsmith/reminder/reminder.dart';
import 'package:reelsmith/settings/settings.dart';

/// Stands in for Android's side of the reminder.
class FakeReminder implements Reminder {
  /// What Android answers about notifications.
  bool allowed = true;
  int asked = 0;

  /// Whether the user just came from the reminder.
  bool tapped = false;

  @override
  void Function()? onTapped;

  @override
  Future<bool> takeTap() async {
    final was = tapped;
    tapped = false;
    return was;
  }

  @override
  Future<bool> allow() async {
    asked++;
    return allowed;
  }

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  void follow(SettingsStore settings, ClipStore store) {}
}
