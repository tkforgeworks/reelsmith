import 'dart:async';

import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';

import '../settings/settings.dart';
import 'reminder.dart';

/// Whether to remind the user to film, and when.
class ReminderChoice extends StatefulWidget {
  const ReminderChoice({
    super.key,
    required this.settings,
    required this.reminder,
  });

  final SettingsStore settings;

  /// Asked for permission when the reminder is turned on. Null leaves that to
  /// the screen around it.
  final Reminder? reminder;

  @override
  State<ReminderChoice> createState() => _ReminderChoiceState();
}

class _ReminderChoiceState extends State<ReminderChoice> {
  late final AppLifecycleListener _lifecycle;

  /// Android doesn't let the app show notifications.
  bool _blocked = false;

  @override
  void initState() {
    super.initState();
    // The user may come back from the phone's settings.
    _lifecycle = AppLifecycleListener(onResume: _check);
    unawaited(_check());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final allowed = await widget.reminder?.isAllowed() ?? true;
    if (!mounted) return;
    // Not worth a mention while the reminder is off and nobody asked.
    final wanted = _blocked || widget.settings.value.remind;
    setState(() => _blocked = wanted && !allowed);
  }

  Future<void> _turn(bool on) async {
    if (on && !(await widget.reminder?.allow() ?? true)) {
      if (mounted) setState(() => _blocked = true);
      return;
    }
    if (mounted) setState(() => _blocked = false);
    await widget.settings.save(widget.settings.value.copyWith(remind: on));
  }

  Future<void> _chooseTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: widget.settings.value.remindAt,
    );
    if (time == null) return;
    await widget.settings.save(widget.settings.value.copyWith(remindAt: time));
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.settings,
    builder: (context, value, _) {
      final on = value.remind && !_blocked;
      return ForgeSettingsGroup(
        children: [
          SwitchListTile(
            title: const Text('Remind me to film'),
            subtitle: Text(
              _blocked
                  ? 'Notifications are off for Reelsmith. Allow them in your '
                        'phone’s settings.'
                  : 'Only if today has no clip yet',
            ),
            value: on,
            onChanged: _turn,
          ),
          ListTile(
            enabled: on,
            title: const Text('Time'),
            trailing: Text(
              value.remindAt.format(context),
              style: ForgeType.ui(
                size: 14,
                weight: FontWeight.w500,
                color: on ? context.colors.primary : context.forge.textGhost,
              ),
            ),
            onTap: _chooseTime,
          ),
        ],
      );
    },
  );
}
