import 'dart:async';

import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';
import 'package:image_picker/image_picker.dart';

import '../app/dates.dart';
import '../clips/clip_database.dart';
import '../clips/clip_maker.dart';
import '../clips/clip_store.dart';
import '../spike/spike_screen.dart';
import 'action_button.dart';
import 'day_card.dart';
import 'day_sheet.dart';
import 'month_grid.dart';

/// The calendar home: a month of days, a card about the selected day and the
/// button to film or add its clip.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.maker,
    this.showChecks = false,
    this.now = DateTime.now,
    this.pickVideo = _pickWithSystem,
  });

  final ClipStore store;
  final ClipMaker maker;

  /// Whether the menu offers the on-phone checks.
  final bool showChecks;
  final DateTime Function() now;

  /// Gets a video's path from the camera or gallery, or null if the user
  /// backs out. The phone's own camera and picker stand in until REEL-5.
  final Future<String?> Function(ClipSource source) pickVideo;

  static Future<String?> _pickWithSystem(ClipSource source) async {
    final file = await ImagePicker().pickVideo(
      source: switch (source) {
        ClipSource.camera => ImageSource.camera,
        ClipSource.gallery => ImageSource.gallery,
      },
    );
    return file?.path;
  }

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// The only shape until the first run asks for one (REEL-9).
  static const _shape = ClipShape.portrait;

  /// Clips by day, or null while they load.
  final _clips = ValueNotifier<Map<String, Clip>?>(null);
  late final StreamSubscription<Map<String, Clip>> _watch;
  late final AppLifecycleListener _lifecycle;

  late DateTime _today = dateOnly(widget.now());
  late DateTime _selected = _today;
  late DateTime _month = DateTime(_today.year, _today.month);
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _watch = widget.store
        .watchAll(_shape)
        .listen(
          (clips) => setState(() => _clips.value = clips),
          onError: (Object e) => setState(() => _loadError = e),
        );
    _lifecycle = AppLifecycleListener(onResume: _checkToday);
  }

  @override
  void dispose() {
    _watch.cancel();
    _lifecycle.dispose();
    _clips.dispose();
    super.dispose();
  }

  /// Moves on to the new day when the app was left open past midnight.
  void _checkToday() {
    final today = dateOnly(widget.now());
    if (today == _today) return;
    setState(() {
      _today = today;
      _select(today);
    });
  }

  void _select(DateTime day) {
    _selected = day;
    _month = DateTime(day.year, day.month);
  }

  void _tapDay(DateTime day) {
    setState(() => _select(day));
    if (_clips.value!.containsKey(dayKey(day))) _openDay(day);
  }

  Future<void> _openDay(DateTime day) => showDaySheet(
    context,
    day: day,
    today: _today,
    clips: _clips,
    store: widget.store,
    onDayChanged: (day) => setState(() => _select(day)),
    onAdd: _add,
    onDelete: (day) => widget.store.delete(day, _shape),
  );

  /// Films or imports a clip for [day], replacing the one it has.
  Future<void> _add(DateTime day, ClipSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));

    final String? video;
    try {
      video = await widget.pickVideo(source);
    } on Exception catch (e) {
      say("Couldn't get a video: $e");
      return;
    }
    if (video == null || !mounted) return;

    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _SavingDialog(),
      ),
    );
    String? message;
    try {
      final result = await widget.maker.make(
        video: video,
        day: day,
        shape: _shape,
        source: source,
        filmedAt: source == ClipSource.camera ? widget.now() : null,
      );
      if (result.clip.galleryUri == null) {
        message = "Saved, but it couldn't be copied to your gallery.";
      }
    } on Exception catch (e) {
      message = "Couldn't save the clip: $e";
    }
    navigator.pop();
    if (message != null) say(message);
  }

  @override
  Widget build(BuildContext context) {
    final clips = _clips.value;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: 20,
        title: Text(
          'Reelsmith',
          style: context.text.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (widget.showChecks) const _HomeMenu(),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            // Keeps the calendar phone-sized on an unfolded screen.
            constraints: const BoxConstraints(maxWidth: 480),
            child: _loadError != null
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text("Your clips couldn't be opened: $_loadError"),
                  )
                : clips == null
                ? const SizedBox.shrink()
                : _content(clips),
          ),
        ),
      ),
    );
  }

  Widget _content(Map<String, Clip> clips) {
    final clip = clips[dayKey(_selected)];
    final todayFilmed = clips.containsKey(dayKey(_today));
    final addToSelected = clip == null && _selected != _today;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MonthHeader(
                  month: _month,
                  today: _today,
                  clips: clips,
                  onChanged: (month) => setState(() => _month = month),
                ),
                const SizedBox(height: 14),
                MonthGrid(
                  month: _month,
                  today: _today,
                  selected: _selected,
                  clips: clips,
                  thumbnail: widget.store.thumbnailFile,
                  onTap: _tapDay,
                ),
                const SizedBox(height: 18),
                ForgeMonoLabel(
                  _selected == _today ? 'Today' : 'Selected',
                  size: 12,
                ),
                const SizedBox(height: 8),
                DayCard(
                  day: _selected,
                  isToday: _selected == _today,
                  clip: clip,
                  firstClip: clips.isEmpty,
                  onOpen: () => _openDay(_selected),
                ),
              ],
            ),
          ),
        ),
        if (addToSelected || !todayFilmed)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: addToSelected
                ? ActionButton(
                    icon: HeroIcons.arrowDownTray,
                    label: 'Add clip for this day',
                    onPressed: () => _add(_selected, ClipSource.gallery),
                  )
                : ActionButton(
                    icon: HeroIcons.plus,
                    label: 'Film today',
                    onPressed: () => _add(_today, ClipSource.camera),
                  ),
          ),
      ],
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.today,
    required this.clips,
    required this.onChanged,
  });

  final DateTime month;
  final DateTime today;
  final Map<String, Clip> clips;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final next = DateTime(month.year, month.month + 1);
    final isCurrent = next.isAfter(today);
    final daysSoFar = isCurrent ? today.day : addDays(next, -1).day;
    final prefix = dayKey(month).substring(0, 8);
    final filmed = clips.keys.where((day) => day.startsWith(prefix)).length;
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous month',
          onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
          icon: const HeroIcon(HeroIcons.chevronLeft),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                monthName(month),
                style: context.text.headlineSmall?.copyWith(fontSize: 24),
              ),
              Text(
                '${month.year} · $filmed OF $daysSoFar DAYS',
                style: ForgeType.mono(
                  size: 12,
                  letterSpacing: 0.7,
                  color: context.forge.textTertiary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Next month',
          onPressed: isCurrent ? null : () => onChanged(next),
          icon: const HeroIcon(HeroIcons.chevronRight),
        ),
      ],
    );
  }
}

/// Make a video (REEL-8), Settings and About (REEL-9) join this menu when
/// they exist.
class _HomeMenu extends StatelessWidget {
  const _HomeMenu();

  @override
  Widget build(BuildContext context) => PopupMenuButton<void>(
    tooltip: 'More options',
    icon: const HeroIcon(HeroIcons.ellipsisHorizontal),
    color: context.colors.surfaceContainerLowest,
    position: PopupMenuPosition.under,
    constraints: const BoxConstraints(minWidth: 220),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ForgeRadii.card),
      side: BorderSide(color: context.colors.outline),
    ),
    itemBuilder: (_) => [
      PopupMenuItem(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const SpikeScreen())),
        child: Row(
          children: [
            HeroIcon(
              HeroIcons.beaker,
              size: 20,
              color: context.colors.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Text('Phone checks', style: context.text.titleSmall),
          ],
        ),
      ),
    ],
  );
}

class _SavingDialog extends StatelessWidget {
  const _SavingDialog();

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Saving your clip…', style: context.text.titleSmall),
          const SizedBox(height: 16),
          const LinearProgressIndicator(),
        ],
      ),
    ),
  );
}
