import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../clips/clip_database.dart' show ClipShape;
import '../reminder/reminder.dart';
import '../reminder/reminder_choice.dart';
import 'about.dart';
import 'settings.dart';
import 'settings_section.dart';
import 'shape_choice.dart';
import 'stamp_choice.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.reminder,
    required this.lockedShape,
    required this.today,
    required this.version,
  });

  final SettingsStore settings;
  final Reminder reminder;

  /// The shape of the clips there are, or null while there are none.
  final ClipShape? lockedShape;
  final DateTime today;
  final String version;

  @override
  Widget build(BuildContext context) {
    Widget link(String label, VoidCallback open) => ListTile(
      title: Text(label),
      trailing: HeroIcon(
        HeroIcons.chevronRight,
        size: 20,
        color: context.forge.textTertiary,
      ),
      onTap: open,
    );
    return Scaffold(
      appBar: AppBar(toolbarHeight: 64, title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              children: [
                SettingsSection(
                  label: 'Daily reminder',
                  child: ReminderChoice(settings: settings, reminder: reminder),
                ),
                SettingsSection(
                  label: 'Video',
                  child: ShapeChoice(settings: settings, locked: lockedShape),
                ),
                SettingsSection(
                  label: 'Date stamp',
                  child: StampChoice(settings: settings, today: today),
                ),
                SettingsSection(
                  label: 'About',
                  child: ForgeSettingsGroup(
                    children: [
                      link(
                        'About Reelsmith',
                        () => openAbout(context, version),
                      ),
                      link(
                        'Open-source licenses',
                        () => openLicenses(context, version),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
