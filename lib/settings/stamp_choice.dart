import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../clips/date_stamp.dart';
import 'settings.dart';

/// Whether clips get a date stamp and how it's written, with [today] as the
/// example. Applies to clips saved from now on: the stamp is part of the
/// picture.
class StampChoice extends StatelessWidget {
  const StampChoice({super.key, required this.settings, required this.today});

  final SettingsStore settings;
  final DateTime today;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings,
    builder: (context, value, _) => ForgeSettingsGroup(
      children: [
        SwitchListTile(
          title: const Text('Show the date on clips'),
          subtitle: const Text('Changes apply to new clips'),
          value: value.showStamp,
          onChanged: (on) => settings.save(value.copyWith(showStamp: on)),
        ),
        ListTile(
          enabled: value.showStamp,
          title: const Text('Format'),
          trailing: Text(
            stampText(today, value.stampFormat),
            style: ForgeType.ui(
              size: 14,
              weight: FontWeight.w500,
              color: value.showStamp
                  ? context.colors.primary
                  : context.forge.textGhost,
            ),
          ),
          onTap: () => _choose(context),
        ),
      ],
    ),
  );

  Future<void> _choose(BuildContext context) async {
    final current = settings.value;
    final chosen = await showModalBottomSheet<StampFormat>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('Date format', style: context.text.titleMedium),
              ),
              for (final format in StampFormat.values)
                ListTile(
                  selected: format == current.stampFormat,
                  title: Text(stampText(today, format)),
                  trailing: format == current.stampFormat
                      ? const HeroIcon(HeroIcons.check, size: 20)
                      : null,
                  onTap: () => Navigator.of(context).pop(format),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    await settings.save(settings.value.copyWith(stampFormat: chosen));
  }
}
