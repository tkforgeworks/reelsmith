import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../clips/clip_database.dart' show ClipShape;
import 'settings.dart';

String shapeName(ClipShape shape) => switch (shape) {
  ClipShape.portrait => 'Portrait',
  ClipShape.landscape => 'Landscape',
};

String shapeRatio(ClipShape shape) => switch (shape) {
  ClipShape.portrait => '9:16',
  ClipShape.landscape => '16:9',
};

/// The video shape: two cards to choose from, or the shape the clips already
/// have.
class ShapeChoice extends StatelessWidget {
  const ShapeChoice({super.key, required this.settings, required this.locked});

  final SettingsStore settings;

  /// The shape of the clips there are, or null while there are none.
  final ClipShape? locked;

  @override
  Widget build(BuildContext context) => switch (locked) {
    final shape? => _locked(context, shape),
    null => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder(
          valueListenable: settings,
          builder: (context, value, _) => IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, shape) in ClipShape.values.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: _ShapeCard(
                      shape: shape,
                      selected: shape == value.shape,
                      onTap: () => settings.save(value.copyWith(shape: shape)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainer,
            borderRadius: BorderRadius.circular(ForgeRadii.card),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HeroIcon(
                HeroIcons.lockClosed,
                size: 20,
                color: context.colors.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This locks when your first clip is saved, so every clip '
                  'joins into one video.',
                  style: ForgeType.ui(
                    size: 14,
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  };

  Widget _locked(BuildContext context, ClipShape shape) => ForgeSettingsGroup(
    children: [
      ListTile(
        title: const Text('Shape'),
        subtitle: const Text(
          'Locked after the first clip so every clip fits one video',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HeroIcon(
              HeroIcons.lockClosed,
              size: 18,
              color: context.colors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              '${shapeName(shape)}\n${shapeRatio(shape)}',
              style: ForgeType.ui(
                size: 14,
                weight: FontWeight.w500,
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ShapeCard extends StatelessWidget {
  const _ShapeCard({
    required this.shape,
    required this.selected,
    required this.onTap,
  });

  final ClipShape shape;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = selected ? c.onPrimaryContainer : c.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: '${shapeName(shape)}, ${shapeRatio(shape)}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.primaryContainer : c.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ForgeRadii.card),
          side: BorderSide(
            color: selected ? c.primary : c.outline,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                SizedBox(
                  height: 96,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: shape.aspectRatio,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ink.withValues(alpha: 0.12),
                          border: Border.all(color: ink, width: 1.5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  shapeName(shape),
                  style: ForgeType.ui(
                    size: 15,
                    weight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                Text(
                  shapeRatio(shape),
                  style: ForgeType.mono(size: 12, letterSpacing: 0, color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
