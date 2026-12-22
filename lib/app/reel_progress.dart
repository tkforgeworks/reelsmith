import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';

/// The progress bar for saving a clip and for making a video. Without a
/// [value] it only shows that something is going on.
class ReelProgress extends StatelessWidget {
  const ReelProgress({super.key, required this.label, this.value});

  final String label;

  /// From 0 to 1.
  final double? value;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ForgeMonoLabel(
                label,
                size: 12,
                color: context.colors.onSurfaceVariant,
              ),
            ),
            if (value != null)
              Text(
                '${(value * 100).round()}%',
                style: ForgeType.mono(size: 14, letterSpacing: 0),
              ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: value,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          backgroundColor: context.colors.surfaceContainerHighest,
          semanticsLabel: label,
        ),
      ],
    );
  }
}
