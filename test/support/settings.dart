import 'package:reelsmith/settings/settings.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Settings kept in memory. Loading again without [keep] forgets them.
Future<SettingsStore> loadSettings({bool keep = false}) {
  if (!keep) {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  }
  return SettingsStore.load();
}
