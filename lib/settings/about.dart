import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';

import '../app/app_badge.dart';

Future<void> openAbout(BuildContext context, String version) => _open(
  context,
  (context) => ForgeAboutScreen(
    appName: 'Reelsmith',
    badge: const AppBadge(),
    version: version,
    blurb:
        'One second a day, every day. Film or import a clip, keep the best '
        'second of it, and join the seconds into one video.',
    onOpenPrivacyPolicy: () => _open(context, (_) => const PrivacyScreen()),
    onOpenLicenses: () => openLicenses(context, version),
  ),
);

Future<void> openLicenses(BuildContext context, String version) => _open(
  context,
  (_) => ForgeLicensesScreen(
    appName: 'Reelsmith',
    licenseName: 'Apache License 2.0',
    version: version,
    sourceLabel: 'github.com/tkforgeworks/reelsmith',
    footnote: 'The logo and other images are all rights reserved.',
  ),
);

Future<void> _open(BuildContext context, WidgetBuilder builder) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));

/// What the app does with the user's data. Keep it true: check it with every
/// new permission, package or feature that touches clips.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _parts = [
    (
      'Your clips stay with you',
      'Reelsmith has no accounts, no ads and no tracking. It doesn’t send '
          'your clips, videos or settings to TK ForgeWorks or anyone else.',
    ),
    (
      'Where clips are kept',
      'Clips are saved inside the app and copied to the “Reelsmith” album in '
          'your gallery. Finished videos go to the “Reelsmith videos” album. '
          'If your phone backs up its gallery or apps, for example to your '
          'Google account, those copies follow your phone’s own settings.',
    ),
    (
      'Camera and microphone',
      'Used only while you film a clip. You can turn either off in your '
          'phone’s settings.',
    ),
    (
      'Sharing',
      'A video leaves the app only when you share it yourself, to the app you '
          'choose.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(toolbarHeight: 64, title: const Text('Privacy policy')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              for (final (title, text) in _parts) ...[
                Text(title, style: context.text.titleMedium),
                const SizedBox(height: 6),
                Text(text, style: context.text.bodyLarge),
                const SizedBox(height: 22),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
