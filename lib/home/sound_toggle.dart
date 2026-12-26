import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

/// Covers a playing video: a tap anywhere switches its sound, and an icon in
/// the bottom-left corner shows whether it's on.
class SoundToggle extends StatelessWidget {
  const SoundToggle({super.key, required this.muted, required this.onTap});

  final bool muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: muted ? 'Turn sound on' : 'Turn sound off',
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: CircleAvatar(
            radius: 16,
            backgroundColor: context.colors.inverseSurface,
            child: HeroIcon(
              muted ? HeroIcons.speakerXMark : HeroIcons.speakerWave,
              size: 18,
              color: context.colors.onInverseSurface,
            ),
          ),
        ),
      ),
    ),
  );
}
