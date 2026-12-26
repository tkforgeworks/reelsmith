import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';

import '../app/dates.dart';
import 'import_rule.dart';

enum ImportAnswer { use, chooseAnother }

/// Explains why a video isn't simply added to [day], and asks what to do.
/// [replaces] says whether the day it was taken already has a clip.
Future<ImportAnswer?> showImportSheet(
  BuildContext context, {
  required ImportVerdict verdict,
  required DateTime day,
  required DateTime? takenAt,
  required DateTime today,
  required bool replaces,
}) {
  String name(DateTime day) =>
      longDate(day) + (day.year == today.year ? '' : ' ${day.year}');
  final wanted = name(day);
  final taken = takenAt == null ? '' : name(dateOnly(takenAt));
  final (title, text, use) = switch (verdict) {
    ImportVerdict.undated => (
      'When was this video taken?',
      'It doesn’t say, so Reelsmith can’t check that it’s from $wanted. Only '
          'use it if you’re sure.',
      'Use it anyway',
    ),
    ImportVerdict.future => (
      'This video’s date can’t be right',
      'It says it was taken on $taken, which is still to come.',
      null,
    ),
    ImportVerdict.otherDay || ImportVerdict.matches => (
      'This video is from another day',
      'It was taken on $taken, so it can’t be used for $wanted. '
          '${replaces ? 'That day already has a clip, which this video would '
                    'replace.' : 'That day has no clip yet.'}',
      replaces ? 'Replace the clip of that day' : 'Add it to that day',
    ),
  };
  return showModalBottomSheet<ImportAnswer>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.colors.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: ForgeType.serif(
                size: 20,
                weight: FontWeight.w600,
                color: context.colors.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              text,
              style: ForgeType.ui(
                color: context.colors.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            if (takenAt != null) ...[
              const SizedBox(height: 12),
              _DateTaken(taken),
            ],
            const SizedBox(height: 24),
            if (use != null) ...[
              FilledButton(
                onPressed: () => Navigator.of(context).pop(ImportAnswer.use),
                child: Text(use),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton(
              onPressed: () =>
                  Navigator.of(context).pop(ImportAnswer.chooseAnother),
              child: const Text('Choose another video'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DateTaken extends StatelessWidget {
  const _DateTaken(this.day);

  final String day;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 56),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: context.colors.primaryContainer,
      border: Border.all(color: context.colors.primary, width: 2),
      borderRadius: BorderRadius.circular(ForgeRadii.card),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Text(
          day,
          style: ForgeType.ui(
            size: 15,
            weight: FontWeight.w600,
            color: context.colors.onPrimaryContainer,
          ),
        ),
        ForgeMonoLabel(
          'Date taken',
          size: 11,
          color: context.colors.onPrimaryContainer,
        ),
      ],
    ),
  );
}
