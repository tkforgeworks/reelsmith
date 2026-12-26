import 'package:flutter/material.dart' hide Clip;
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../app/dates.dart';
import '../clips/clip_database.dart';

/// `4:42 PM`, in the phone's 12 or 24-hour style, or null when unknown.
String? filmedTime(BuildContext context, Clip clip) {
  final filmedAt = clip.filmedAt;
  if (filmedAt == null) return null;
  return MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay.fromDateTime(DateTime.parse(filmedAt)),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
}

/// What the selected day has: its clip, or a nudge to add one.
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.day,
    required this.isToday,
    required this.clip,
    required this.firstClip,
    required this.onOpen,
  });

  final DateTime day;
  final bool isToday;
  final Clip? clip;

  /// Whether there are no clips at all yet.
  final bool firstClip;

  /// Opens the day's clip.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final x = context.forge;
    final clip = this.clip;
    if (clip != null) {
      final time = filmedTime(context, clip);
      return _Card(
        icon: HeroIcons.check,
        iconColor: x.success,
        iconFill: x.successContainer,
        title: longDate(day),
        text: '${time == null ? 'Filmed' : 'Filmed $time'}. Tap to see it.',
        onTap: onOpen,
      );
    }
    if (isToday && firstClip) {
      return _Card(
        icon: HeroIcons.videoCamera,
        iconColor: context.colors.onPrimaryContainer,
        iconFill: context.colors.primaryContainer,
        title: 'Film your first second',
        text:
            'One second a day, and every day shows up on the calendar. '
            'Tap an earlier day to add a video you already have.',
      );
    }
    return _Card(
      icon: HeroIcons.exclamationTriangle,
      iconColor: x.onWarning,
      iconFill: x.warning,
      warning: true,
      title: isToday ? 'Today isn’t filmed yet' : 'No clip for this day',
      text: isToday
          ? '${longDate(day)}. Film or import a clip before the day ends.'
          : '${longDate(day)}.',
      aside: isToday
          ? null
          : 'A past day can’t be filmed, but you can add a video from your '
                'gallery.',
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.icon,
    required this.iconColor,
    required this.iconFill,
    required this.title,
    required this.text,
    this.aside,
    this.warning = false,
    this.onTap,
  });

  final HeroIcons icon;
  final Color iconColor;
  final Color iconFill;
  final String title;
  final String text;
  final String? aside;
  final bool warning;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final x = context.forge;
    final aside = this.aside;
    return Card(
      color: warning ? x.warningContainer : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ForgeRadii.card),
        side: BorderSide(
          color: warning ? x.warning : c.outline,
          width: warning ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(ForgeRadii.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: onTap == null
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: iconFill,
                child: HeroIcon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: ForgeType.ui(
                        size: warning ? 16 : 15,
                        weight: warning ? FontWeight.w700 : FontWeight.w600,
                        color: warning ? x.onWarningContainer : c.onSurface,
                        height: 1.4,
                      ),
                    ),
                    Text(
                      text,
                      style: ForgeType.ui(
                        color: warning
                            ? x.onWarningContainer
                            : c.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    if (aside != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          aside,
                          style: ForgeType.serif(
                            size: 13,
                            italic: true,
                            color: x.onWarningContainer,
                            height: 1.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (onTap != null)
                HeroIcon(
                  HeroIcons.chevronRight,
                  size: 20,
                  color: x.textTertiary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
