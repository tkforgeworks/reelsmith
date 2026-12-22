import 'package:flutter/material.dart';
import 'package:heroicons/heroicons.dart';

/// The big button at the bottom of a screen or sheet.
class ActionButton extends StatelessWidget {
  const ActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final HeroIcons icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(56),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 16),
    ),
    onPressed: onPressed,
    icon: HeroIcon(icon, size: 22),
    label: Text(label),
  );
}
