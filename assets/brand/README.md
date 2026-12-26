# Brand assets

All files in this directory are **all rights reserved** (see `NOTICE` at the
repo root); they are not covered by the Apache-2.0 grant.

The logo is the "one frame lit" film strip, white on a gradient circle. The
layout matches Cheesy Scribe's `assets/brand/`.

| File | What it is |
|---|---|
| `filmstrip.svg` | The glyph on its own: 24×24, 1.8 stroke, round caps and joins, `currentColor`. `FilmstripGlyph` in `lib/app/app_badge.dart` paints the same geometry, and `AppBadge` puts it on the gradient circle. |
| `launcher/icon-legacy.png` | 512×512 legacy launcher icon: cream rounded square (4 % padding, 20 % corner radius) with the badge at 62 % of the canvas. |
| `launcher/icon-foreground.png` | 512×512 adaptive-icon foreground: the badge filling the 66 dp safe zone (90 % of the canvas, because flutter_launcher_icons adds a 16 % inset) on a transparent canvas. |
| `launcher/icon-monochrome.png` | 512×512 adaptive-icon monochrome layer (Android 13 themed icons): the glyph in black on transparent. |
| `launcher/svg/*.svg` | Vector masters for the three launcher PNGs. |
| `store/play-store-icon-512.png` | 512×512 PNG for the Play Console "App icon" field: full-bleed cream square, no rounded corners, no transparency. Play applies its own corner mask. |
| `store/play-store-icon.svg` | Vector master for the Play icon. |

## Colours

| Role | Value |
|---|---|
| Badge gradient, top left ("edge") | `#1EA3A8` |
| Badge gradient, bottom right ("base") | `#0E5A66` |
| Tile and adaptive-icon background | `#FAF6EE` (cream, as in Cheesy Scribe) |
| Glyph | `#FFFFFF` |

The gradient runs corner to corner of the badge's bounding square
(`Alignment.topLeft` to `Alignment.bottomRight`).

## Regenerating the launcher icon

The PNGs here were rendered from the SVGs. After changing them:

```sh
dart pub global activate flutter_launcher_icons 0.14.4
dart pub global run flutter_launcher_icons
```

That rewrites `android/app/src/main/res/mipmap-*`, the `ic_launcher_*`
drawables, `mipmap-anydpi-v26/ic_launcher.xml` and the
`ic_launcher_background` colour from the `flutter_launcher_icons` block in
`pubspec.yaml`. Commit the generated files. The tool runs globally rather than
as a dev dependency because its pins would hold back packages the app ships
with.
