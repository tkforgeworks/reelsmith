import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';

/// The app's colour. Everything else is derived from it, so a new brand
/// colour changes only this line. Teal is temporary (REEL-20).
const _seed = Color(0xFF1E6A72);

/// `forge_ui`'s theme with every surface two tones darker, so no screen has a
/// pure white background. Light only. FU-14 would move the shift into
/// `forge_ui`.
ThemeData reelsmithTheme() {
  final base = forgeColorScheme(seed: _seed);
  final scheme = base.copyWith(
    surface: base.surfaceContainer,
    surfaceContainerLowest: base.surface,
    surfaceContainerLow: base.surfaceContainerHigh,
    surfaceContainer: base.surfaceContainerHighest,
    surfaceContainerHigh: base.surfaceDim,
  );
  return forgeTheme(
    seed: _seed,
    colorScheme: scheme,
    // The derived colour is too faint on the darker surfaces.
    tokens: ForgeTokens.standard(scheme)
        .copyWith(textTertiary: const Color(0xFF596163)),
  );
}

/// The dark theme of the screens built around a picture: the camera and
/// picking the second. Filled buttons keep the light theme's colour.
ThemeData captureTheme() {
  final light = forgeColorScheme(seed: _seed);
  return forgeTheme(
    seed: _seed,
    brightness: Brightness.dark,
    colorScheme: forgeColorScheme(seed: _seed, brightness: Brightness.dark)
        .copyWith(
          primary: light.primary,
          onPrimary: light.onPrimary,
          onSurface: const Color(0xFFFFFFFF),
        ),
  );
}
