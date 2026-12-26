import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';

/// A label over one group of settings.
class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ForgeMonoLabel(label, size: 12),
      const SizedBox(height: 8),
      child,
      const SizedBox(height: 20),
    ],
  );
}
