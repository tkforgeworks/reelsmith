import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';

/// The placeholder logo, drawn like the launcher icon. Goes when the real
/// logo is ready.
class AppBadge extends StatelessWidget {
  const AppBadge({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 72,
      height: 72,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          // As in res/drawable/ic_launcher_background.xml.
          colors: [Color(0xFF2FA3AE), Color(0xFF0F454B)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        'RS',
        textScaler: TextScaler.noScaling,
        style: ForgeType.ui(
          size: 30,
          weight: FontWeight.w700,
          color: const Color(0xFFFFFFFF),
        ),
      ),
    ),
  );
}
