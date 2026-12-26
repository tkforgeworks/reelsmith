import 'dart:io';

import 'package:flutter/material.dart' hide Clip;
import 'package:flutter/material.dart' as material show Clip;
import 'package:forge_ui/forge_ui.dart';

import '../app/dates.dart';
import '../clips/clip_database.dart';
import 'dashed_border.dart';

/// One month as a grid of days, Sunday first. Filmed days show their
/// thumbnail. Days without a clip since the first one are marked as missed;
/// days before it aren't, so a new user doesn't start with a wall of
/// warnings.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.selected,
    required this.clips,
    required this.thumbnail,
    required this.onTap,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final Map<String, Clip> clips;
  final File? Function(Clip) thumbnail;

  /// Called for today and past days; future days can't be tapped.
  final ValueChanged<DateTime> onTap;

  static const _gap = 5.0;

  @override
  Widget build(BuildContext context) {
    final leading = month.weekday % 7;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final weeks = ((leading + days) / 7).ceil();
    final first = clips.keys.fold<String?>(
      null,
      (a, b) => a == null || b.compareTo(a) < 0 ? b : a,
    );

    Widget cell(int index) {
      final number = index - leading + 1;
      if (number < 1 || number > days) return const SizedBox.shrink();
      final day = DateTime(month.year, month.month, number);
      final clip = clips[dayKey(day)];
      return _DayCell(
        key: ValueKey(dayKey(day)),
        day: day,
        filmed: clip != null,
        thumbnail: clip == null ? null : thumbnail(clip),
        isToday: day == today,
        isFuture: day.isAfter(today),
        missed: first != null && dayKey(day).compareTo(first) > 0,
        selected: day == selected,
        onTap: () => onTap(day),
      );
    }

    Widget row(List<Widget> cells) => Row(
      children: [
        for (final (i, c) in cells.indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(child: c),
        ],
      ],
    );

    // The tiles have a fixed size, so their text can't grow; screen readers
    // get full labels.
    return MediaQuery.withNoTextScaling(
      child: Column(
        children: [
          ExcludeSemantics(
            child: row([
              for (final letter in 'SMTWTFS'.characters)
                Text(
                  letter,
                  textAlign: TextAlign.center,
                  style: ForgeType.mono(
                    size: 12,
                    letterSpacing: 0,
                    color: context.forge.textTertiary,
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 4),
          for (var week = 0; week < weeks; week++) ...[
            const SizedBox(height: _gap),
            SizedBox(
              height: 58,
              child: row([for (var i = 0; i < 7; i++) cell(week * 7 + i)]),
            ),
          ],
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.filmed,
    required this.thumbnail,
    required this.isToday,
    required this.isFuture,
    required this.missed,
    required this.selected,
    required this.onTap,
  });

  final DateTime day;
  final bool filmed;
  final File? thumbnail;
  final bool isToday;
  final bool isFuture;
  final bool missed;
  final bool selected;
  final VoidCallback onTap;

  static final _radius = BorderRadius.circular(ForgeRadii.card);

  @override
  Widget build(BuildContext context) {
    // Today without a clip already stands out on its own.
    final ring = selected && (filmed || !isToday);
    return Semantics(
      container: true,
      button: !isFuture,
      selected: selected,
      label: [
        shortDate(day),
        if (isToday) 'today',
        if (filmed) 'filmed' else if (!isFuture) 'no clip',
      ].join(', '),
      onTap: isFuture ? null : onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: isFuture ? null : onTap,
        child: Stack(
          clipBehavior: material.Clip.none,
          fit: StackFit.expand,
          children: [
            if (filmed) _filmed(context) else _empty(context),
            if (ring)
              Positioned.fill(
                left: -5,
                top: -5,
                right: -5,
                bottom: -5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: context.colors.primary, width: 3),
                    borderRadius: BorderRadius.circular(ForgeRadii.card + 5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _filmed(BuildContext context) {
    final c = context.colors;
    final file = thumbnail;
    final badge = Container(
      height: 18,
      constraints: const BoxConstraints(minWidth: 18),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isToday ? c.primary : c.onSurface,
        borderRadius: BorderRadius.circular(ForgeRadii.tag),
      ),
      child: Center(widthFactor: 1, child: _label('${day.day}', 11, c.surface)),
    );
    return Container(
      clipBehavior: material.Clip.antiAlias,
      decoration: BoxDecoration(color: c.primary, borderRadius: _radius),
      foregroundDecoration: isToday
          ? BoxDecoration(
              border: Border.all(color: c.primary, width: 2),
              borderRadius: _radius,
            )
          : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (file != null)
            Image.file(
              file,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          if (isToday) ...[
            Positioned(left: 5, top: 5, child: badge),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 17,
              child: ColoredBox(
                color: c.primary,
                child: Center(child: _label('TODAY', 9, c.onPrimary)),
              ),
            ),
          ] else
            Positioned(left: 4, bottom: 4, child: badge),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final c = context.colors;
    final x = context.forge;
    if (isToday) {
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: c.primaryContainer,
          border: Border.all(color: c.primary, width: 2),
          borderRadius: _radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _label('${day.day}', 12, c.onPrimaryContainer),
            _label('TODAY', 9, c.onPrimaryContainer),
          ],
        ),
      );
    }
    final number = Positioned(
      left: 6,
      bottom: 5,
      child: _label(
        '${day.day}',
        12,
        isFuture ? x.textGhost : x.textTertiary,
        FontWeight.w500,
      ),
    );
    if (isFuture || !missed) return Stack(children: [number]);
    return CustomPaint(
      painter: DashedBorder(color: x.warning, radius: ForgeRadii.card),
      child: Stack(
        children: [
          number,
          Positioned(
            top: 6,
            right: 6,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: x.warning,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(
    String text,
    double size,
    Color color, [
    FontWeight weight = FontWeight.w600,
  ]) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    style: ForgeType.mono(
      size: size,
      weight: weight,
      letterSpacing: 0,
      color: color,
    ).copyWith(height: 1.1),
  );
}
