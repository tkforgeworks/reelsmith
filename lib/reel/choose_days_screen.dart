import 'package:flutter/material.dart' hide Clip;
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../app/dates.dart';
import '../clips/clip_database.dart';
import 'reel_plan.dart';

/// Picks the first and last day of a video from a scrolling calendar. Closes
/// with the two days, or null when the user backs out.
class ChooseDaysScreen extends StatefulWidget {
  const ChooseDaysScreen({super.key, required this.today, required this.clips});

  final DateTime today;
  final Map<String, Clip> clips;

  @override
  State<ChooseDaysScreen> createState() => _ChooseDaysScreenState();
}

class _ChooseDaysScreenState extends State<ChooseDaysScreen> {
  DateTime? _from;
  DateTime? _to;

  late final List<DateTime> _months = () {
    final today = widget.today;
    var month = ReelPlan.firstDay(widget.clips) ?? today;
    month = DateTime(month.year, month.month);
    return [
      for (
        ;
        !month.isAfter(today);
        month = DateTime(month.year, month.month + 1)
      )
        month,
    ];
  }();

  void _tap(DateTime day) => setState(() {
    final from = _from;
    if (from == null || _to != null || day.isBefore(from)) {
      _from = day;
      _to = null;
    } else {
      _to = day;
    }
  });

  @override
  Widget build(BuildContext context) {
    final (from, to) = (_from, _to);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        leading: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
          icon: const HeroIcon(HeroIcons.xMark),
        ),
        title: Text('Choose days', style: context.text.titleMedium),
        actions: [
          TextButton(
            onPressed: from == null || to == null
                ? null
                : () => Navigator.of(context).pop((from, to)),
            child: const Text('Done'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: _EndCard(
                          label: 'From',
                          day: from,
                          active: from == null || to != null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _EndCard(
                          label: 'To',
                          day: to,
                          active: from != null && to == null,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    itemCount: _months.length + 1,
                    itemBuilder: (context, i) => i == _months.length
                        ? Text(
                            'Tap a start day, then an end day.',
                            style: context.text.bodyMedium?.copyWith(
                              color: context.forge.textTertiary,
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: _Month(
                              month: _months[i],
                              today: widget.today,
                              from: from,
                              to: to,
                              clips: widget.clips,
                              onTap: _tap,
                            ),
                          ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: Text(
                    _summary(from, to),
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _summary(DateTime? from, DateTime? to) {
    if (from == null) return 'Choose the first day';
    if (to == null) return 'Choose the last day';
    final plan = ReelPlan.between(from, to, widget.clips);
    final filmed = plan.clips.length;
    return '${countDays(plan.days)}, $filmed with clips'
        '${filmed == 0 ? '' : ' · about ${reelLength(filmed)}'}';
  }
}

class _EndCard extends StatelessWidget {
  const _EndCard({
    required this.label,
    required this.day,
    required this.active,
  });

  final String label;
  final DateTime? day;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final day = this.day;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceContainerLowest,
        border: Border.all(
          color: active ? c.primary : c.outline,
          width: active ? 2 : 1,
          // Outside, so the text doesn't move when the card becomes active.
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
        borderRadius: BorderRadius.circular(ForgeRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ForgeMonoLabel(label, size: 12),
          Text(
            day == null ? '–' : briefDate(day),
            style: context.text.titleSmall?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: active ? c.primary : c.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({
    required this.month,
    required this.today,
    required this.from,
    required this.to,
    required this.clips,
    required this.onTap,
  });

  final DateTime month, today;
  final DateTime? from, to;
  final Map<String, Clip> clips;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final leading = month.weekday % 7;
    final days = DateTime(month.year, month.month + 1, 0).day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${monthName(month)} ${month.year}',
          style: context.text.headlineSmall?.copyWith(fontSize: 20),
        ),
        const SizedBox(height: 12),
        // The cells have a fixed size, so their text can't grow.
        MediaQuery.withNoTextScaling(
          child: Column(
            children: [
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (final letter in 'SMTWTFS'.characters)
                      Expanded(
                        child: Text(
                          letter,
                          textAlign: TextAlign.center,
                          style: ForgeType.mono(
                            size: 12,
                            letterSpacing: 0,
                            color: context.forge.textTertiary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (var start = 1 - leading; start <= days; start += 7)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var n = start; n < start + 7; n++)
                          Expanded(
                            child: n < 1 || n > days
                                ? const SizedBox.shrink()
                                : _day(
                                    context,
                                    DateTime(month.year, month.month, n),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _day(BuildContext context, DateTime day) {
    final c = context.colors;
    final (from, to) = (this.from, this.to);
    final isFuture = day.isAfter(today);
    final filmed = clips.containsKey(dayKey(day));
    final isStart = day == from;
    final isEnd = day == (to ?? from);
    final isBetween =
        from != null && to != null && day.isAfter(from) && day.isBefore(to);
    final selected = isStart || isEnd;
    const round = Radius.circular(22);
    return Semantics(
      container: true,
      button: !isFuture,
      selected: selected || isBetween,
      label: [
        '${shortDate(day)} ${day.year}',
        if (filmed) 'filmed' else if (!isFuture) 'no clip',
      ].join(', '),
      onTap: isFuture ? null : () => onTap(day),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: isFuture ? null : () => onTap(day),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? c.primary
                : isBetween
                ? c.primaryContainer
                : null,
            borderRadius: BorderRadius.horizontal(
              left: isStart ? round : Radius.zero,
              right: isEnd ? round : Radius.zero,
            ),
          ),
          child: Text(
            '${day.day}',
            // Days with a clip stand out, so it's clear what a range holds.
            style: context.text.bodyMedium?.copyWith(
              fontWeight: filmed ? FontWeight.w700 : FontWeight.w400,
              color: selected
                  ? c.onPrimary
                  : isBetween
                  ? c.onPrimaryContainer
                  : isFuture
                  ? context.forge.textGhost
                  : filmed
                  ? c.onSurface
                  : context.forge.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}
