import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Clip;
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../app/dates.dart';
import '../clips/clip_database.dart';
import '../clips/clip_store.dart';
import 'action_button.dart';
import 'clip_player.dart';
import 'dashed_border.dart';
import 'day_card.dart';

/// Opens the day view on [day]: its clip with replace and delete, or a way to
/// add one. The arrows move through the days up to [today].
Future<void> showDaySheet(
  BuildContext context, {
  required DateTime day,
  required DateTime today,
  required ValueListenable<Map<String, Clip>?> clips,
  required ClipStore store,
  required ValueChanged<DateTime> onDayChanged,
  required void Function(DateTime day, ClipSource source) onAdd,
  required Future<void> Function(DateTime day) onDelete,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 480),
  builder: (_) => _DaySheet(
    day: day,
    today: today,
    clips: clips,
    store: store,
    onDayChanged: onDayChanged,
    onAdd: onAdd,
    onDelete: onDelete,
  ),
);

class _DaySheet extends StatefulWidget {
  const _DaySheet({
    required this.day,
    required this.today,
    required this.clips,
    required this.store,
    required this.onDayChanged,
    required this.onAdd,
    required this.onDelete,
  });

  final DateTime day;
  final DateTime today;
  final ValueListenable<Map<String, Clip>?> clips;
  final ClipStore store;
  final ValueChanged<DateTime> onDayChanged;
  final void Function(DateTime day, ClipSource source) onAdd;
  final Future<void> Function(DateTime day) onDelete;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late DateTime _day = widget.day;

  void _move(int days) {
    setState(() => _day = addDays(_day, days));
    widget.onDayChanged(_day);
  }

  void _add(ClipSource source) {
    Navigator.of(context).pop();
    widget.onAdd(_day, source);
  }

  Future<void> _delete() async {
    final deleted = await showForgeConfirmSheet(
      context,
      title: 'Delete this clip?',
      aside:
          '${longDate(_day)}. It’s also removed from the Reelsmith album in '
          'your gallery.',
      confirmLabel: 'Delete',
      onConfirmAsync: () async {
        try {
          await widget.onDelete(_day);
          return null;
        } on Exception catch (e) {
          return 'Couldn’t delete it: $e';
        }
      },
    );
    if (deleted && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: ValueListenableBuilder(
        valueListenable: widget.clips,
        builder: (context, clips, _) {
          final clip = clips?[dayKey(_day)];
          return Column(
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
              ...clip == null ? _empty(context) : _filmed(context, clip),
            ],
          );
        },
      ),
    ),
  );

  Widget get _previous => _Arrow(
    icon: HeroIcons.chevronLeft,
    tooltip: 'Previous day',
    onPressed: () => _move(-1),
  );

  Widget get _next => _Arrow(
    icon: HeroIcons.chevronRight,
    tooltip: 'Next day',
    onPressed: _day.isBefore(widget.today) ? () => _move(1) : null,
  );

  Widget _date(BuildContext context) => ForgeMonoLabel(
    longDate(_day),
    size: 12,
    color: context.colors.onSurfaceVariant,
  );

  List<Widget> _filmed(BuildContext context, Clip clip) {
    final c = context.colors;
    final time = filmedTime(context, clip);
    Widget button(HeroIcons icon, String label, Color color, VoidCallback go) =>
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color),
              textStyle: context.text.labelLarge?.copyWith(fontSize: 15),
            ),
            onPressed: go,
            icon: HeroIcon(icon, size: 20),
            label: Text(label),
          ),
        );
    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          _date(context),
          if (time != null)
            Text(
              'Filmed $time',
              style: ForgeType.ui(size: 13, color: context.forge.textTertiary),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Flexible(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _previous,
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: AspectRatio(
                  aspectRatio: switch (clip.shape) {
                    ClipShape.portrait => 9 / 16,
                    ClipShape.landscape => 16 / 9,
                  },
                  child: ClipPlayer(
                    key: ValueKey(clip.fileName),
                    video: widget.store.videoFile(clip),
                    thumbnail: widget.store.thumbnailFile(clip),
                  ),
                ),
              ),
            ),
            _next,
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          button(
            HeroIcons.arrowsRightLeft,
            'Replace',
            c.primary,
            // Today can be filmed again; a past day can't.
            () => _add(
              _day == widget.today ? ClipSource.camera : ClipSource.gallery,
            ),
          ),
          const SizedBox(width: 12),
          button(HeroIcons.trash, 'Delete', c.error, _delete),
        ],
      ),
    ];
  }

  List<Widget> _empty(BuildContext context) {
    final x = context.forge;
    final isToday = _day == widget.today;
    return [
      Row(
        children: [
          _previous,
          Expanded(child: Center(child: _date(context))),
          _next,
        ],
      ),
      const SizedBox(height: 12),
      Flexible(
        child: SingleChildScrollView(
          child: CustomPaint(
            foregroundPainter: DashedBorder(
              color: x.warning,
              radius: ForgeRadii.card,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
              decoration: BoxDecoration(
                color: x.warningContainer,
                borderRadius: BorderRadius.circular(ForgeRadii.card),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: x.warning,
                    child: HeroIcon(
                      HeroIcons.exclamationTriangle,
                      size: 26,
                      color: x.onWarning,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isToday ? 'Today isn’t filmed yet' : 'No clip for this day',
                    textAlign: TextAlign.center,
                    style: ForgeType.serif(
                      size: 20,
                      weight: FontWeight.w600,
                      color: x.onWarningContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isToday
                        ? 'Film a clip before the day ends.'
                        : 'A past day can’t be filmed. Add a video you took '
                              'that day from your gallery.',
                    textAlign: TextAlign.center,
                    style: ForgeType.ui(
                      color: x.onWarningContainer,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 24),
      if (isToday)
        ActionButton(
          icon: HeroIcons.plus,
          label: 'Film today',
          onPressed: () => _add(ClipSource.camera),
        )
      else
        ActionButton(
          icon: HeroIcons.arrowDownTray,
          label: 'Add clip for this day',
          onPressed: () => _add(ClipSource.gallery),
        ),
    ];
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final HeroIcons icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton.outlined(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      fixedSize: const Size.square(44),
      side: BorderSide(color: context.colors.outline),
      foregroundColor: context.colors.onSurfaceVariant,
    ),
    icon: HeroIcon(icon, size: 20),
  );
}
