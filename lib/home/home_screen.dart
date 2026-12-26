import 'dart:async';

import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../app/dates.dart';
import '../capture/capture.dart';
import '../clips/clip_database.dart';
import '../clips/clip_store.dart';
import '../reel/make_video_screen.dart';
import '../reel/reel_maker.dart';
import '../reminder/reminder.dart';
import '../settings/about.dart';
import '../settings/settings.dart';
import '../settings/settings_screen.dart';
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
    required this.capture,
    required this.reelMaker,
    required this.settings,
    required this.reminder,
    required this.version,
    this.showChecks = false,
    this.now = DateTime.now,
  });

  final ClipStore store;
  final Capture capture;
  final ReelMaker reelMaker;
  final SettingsStore settings;
  final Reminder reminder;
  final String version;

  /// Whether the menu offers the on-phone checks.
  final bool showChecks;
  final DateTime Function() now;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// The shape of the clips there are, or null while there are none.
  ClipShape? _lockedShape;
  ClipShape get _shape => _lockedShape ?? widget.settings.value.shape;

  /// Clips by day, or null while they load.
  final _clips = ValueNotifier<Map<String, Clip>?>(null);
  late final StreamSubscription<ClipLibrary> _watch;
  late final AppLifecycleListener _lifecycle;

  late DateTime _today = dateOnly(widget.now());
  late DateTime _selected = _today;
  late DateTime _month = DateTime(_today.year, _today.month);
  Object? _loadError;

  /// Whether a clip or a video is being made, which a tapped reminder must
  /// not interrupt.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _watch = widget.store.watchAll().listen(
      _show,
      onError: (Object e) => setState(() => _loadError = e),
    );
    _lifecycle = AppLifecycleListener(onResume: _checkToday);
    widget.reminder.onTapped = _checkReminder;
  }

  @override
  void dispose() {
    widget.reminder.onTapped = null;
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

  void _show(ClipLibrary library) {
    final isFirst = _clips.value == null;
    setState(() {
      _lockedShape = library.lockedShape;
      _clips.value = library.byDay;
    });
    if (isFirst) unawaited(_checkReminder());
  }

  /// Opens the camera when the user came from the reminder.
  Future<void> _checkReminder() async {
    // Without the clips their shape isn't known. Runs again once they load.
    if (_clips.value == null || !await widget.reminder.takeTap()) return;
    if (!mounted || _busy) return;
    _checkToday();
    if (_clips.value!.containsKey(dayKey(_today))) return;
    await _add(_today, ClipSource.camera);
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

  Future<void> _whileBusy(Future<void> Function() action) async {
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  /// Films or imports a clip for [day], replacing the one it has.
  Future<void> _add(DateTime day, ClipSource source) => _whileBusy(
    () => switch (source) {
      ClipSource.camera => widget.capture.film(
        context,
        day: day,
        shape: _shape,
      ),
      ClipSource.gallery => widget.capture.import(
        context,
        day: day,
        shape: _shape,
      ),
    },
  );

  Future<void> _makeVideo(Map<String, Clip> clips) => _whileBusy(
    () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MakeVideoScreen(
          maker: widget.reelMaker,
          clips: clips,
          shape: _shape,
          today: _today,
        ),
      ),
    ),
  );

  Future<void> _openSettings() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SettingsScreen(
        settings: widget.settings,
        reminder: widget.reminder,
        lockedShape: _lockedShape,
        today: _today,
        version: widget.version,
      ),
    ),
  );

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
          _HomeMenu(
            onMakeVideo: clips == null ? null : () => _makeVideo(clips),
            onSettings: clips == null ? null : _openSettings,
            onAbout: () => openAbout(context, widget.version),
            showChecks: widget.showChecks,
          ),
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

class _HomeMenu extends StatelessWidget {
  const _HomeMenu({
    required this.onMakeVideo,
    required this.onSettings,
    required this.onAbout,
    required this.showChecks,
  });

  /// Null until the clips have loaded.
  final VoidCallback? onMakeVideo, onSettings;
  final VoidCallback onAbout;
  final bool showChecks;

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
      _item(context, HeroIcons.film, 'Make a video', onMakeVideo),
      _item(context, HeroIcons.cog6Tooth, 'Settings', onSettings),
      _item(context, HeroIcons.informationCircle, 'About', onAbout),
      if (showChecks)
        _item(
          context,
          HeroIcons.beaker,
          'Phone checks',
          () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const SpikeScreen())),
        ),
    ],
  );

  PopupMenuItem<void> _item(
    BuildContext context,
    HeroIcons icon,
    String label,
    VoidCallback? onTap,
  ) => PopupMenuItem(
    onTap: onTap,
    enabled: onTap != null,
    child: Row(
      children: [
        HeroIcon(icon, size: 20, color: context.colors.onSurfaceVariant),
        const SizedBox(width: 12),
        Text(label, style: context.text.titleSmall),
      ],
    ),
  );
}
