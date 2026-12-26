import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../app/app_badge.dart';
import '../clips/clip_database.dart' show ClipShape;
import '../reminder/reminder.dart';
import '../reminder/reminder_choice.dart';
import '../settings/settings.dart';
import '../settings/settings_section.dart';
import '../settings/shape_choice.dart';
import '../settings/stamp_choice.dart';

/// The short tour before the calendar: what the app does, the choices that
/// shape every clip, and why it asks for permissions. Marks the first run
/// done in [settings], which is what leaves this screen.
class FirstRunScreen extends StatefulWidget {
  const FirstRunScreen({
    super.key,
    required this.settings,
    required this.lockedShape,
    required this.askPermissions,
    required this.reminder,
    this.now = DateTime.now,
  });

  final SettingsStore settings;

  /// The shape of the clips there are, if any: someone updating from an older
  /// version may have some.
  final Future<ClipShape?> Function() lockedShape;

  final Reminder reminder;

  /// Shows Android's questions about filming. Whatever the answers, the app
  /// goes on.
  final Future<void> Function() askPermissions;
  final DateTime Function() now;

  @override
  State<FirstRunScreen> createState() => _FirstRunScreenState();
}

class _FirstRunScreenState extends State<FirstRunScreen> {
  static const _titles = ['', 'Set up', 'Permissions'];

  final _pages = PageController();
  int _page = 0;
  bool _asking = false;

  /// If the clips can't be read, the calendar says so later.
  late final Future<ClipShape?> _locked = widget.lockedShape().then(
    (shape) => shape,
    onError: (_) => null,
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) => _pages.animateToPage(
    page,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeInOut,
  );

  Future<void> _finish({required bool remind}) => widget.settings.save(
    widget.settings.value.copyWith(firstRunDone: true, remind: remind),
  );

  Future<void> _allowAndStart() async {
    setState(() => _asking = true);
    var remind = false;
    try {
      await widget.askPermissions();
      // Without permission the reminder is off, so turning it on asks again.
      remind = widget.settings.value.remind && await widget.reminder.allow();
    } on Exception {
      // Asked again when the feature is first used.
    }
    await _finish(remind: remind);
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _titles.length - 1;
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_asking) _goTo(_page - 1);
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          leading: _page == 0
              ? null
              : IconButton(
                  tooltip: 'Back',
                  onPressed: _asking ? null : () => _goTo(_page - 1),
                  icon: const HeroIcon(HeroIcons.chevronLeft),
                ),
          title: Text(_titles[_page]),
          actions: [
            if (!last)
              TextButton(
                onPressed: () => _finish(remind: false),
                child: const Text('Skip'),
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
                children: [
                  Expanded(
                    child: PageView(
                      controller: _pages,
                      onPageChanged: (page) => setState(() => _page = page),
                      children: [
                        _scroll(_welcome(context)),
                        _scroll(_setUp()),
                        _scroll(_permissions(context)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                    child: Column(
                      children: [
                        _Dots(count: _titles.length, current: _page),
                        const SizedBox(height: 20),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: _asking
                              ? null
                              : last
                              ? _allowAndStart
                              : () => _goTo(_page + 1),
                          child: Text(last ? 'Allow and start' : 'Next'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _scroll(List<Widget> children) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  List<Widget> _welcome(BuildContext context) => [
    const SizedBox(height: 40),
    const Center(child: AppBadge()),
    const SizedBox(height: 40),
    ForgeMonoLabel(
      'Welcome to Reelsmith',
      size: 12,
      color: context.colors.primary,
    ),
    const SizedBox(height: 12),
    Text(
      'One second a day, every day.',
      style: ForgeType.serif(
        size: 32,
        weight: FontWeight.w600,
        color: context.colors.onSurface,
      ),
    ),
    const SizedBox(height: 12),
    Text(
      'Film or import a clip each day and keep the best second of it. When '
      'you like, the app joins the seconds into one short video.',
      style: ForgeType.serif(size: 17, color: context.colors.onSurfaceVariant),
    ),
  ];

  List<Widget> _setUp() => [
    SettingsSection(
      label: 'Video shape',
      child: FutureBuilder(
        future: _locked,
        builder: (_, locked) => locked.connectionState == ConnectionState.done
            ? ShapeChoice(settings: widget.settings, locked: locked.data)
            : const SizedBox(height: 160),
      ),
    ),
    SettingsSection(
      label: 'Date stamp',
      child: StampChoice(settings: widget.settings, today: widget.now()),
    ),
    SettingsSection(
      label: 'Daily reminder',
      // Permission comes on the next page.
      child: ReminderChoice(settings: widget.settings, reminder: null),
    ),
  ];

  List<Widget> _permissions(BuildContext context) => [
    Text(
      'Android asks for each of these next. Here is why, before it does.',
      style: ForgeType.serif(size: 16, color: context.colors.onSurfaceVariant),
    ),
    const SizedBox(height: 16),
    ForgeSettingsGroup(
      children: [
        const _Reason(HeroIcons.videoCamera, 'Camera', 'To film today’s clip.'),
        const _Reason(
          HeroIcons.microphone,
          'Microphone',
          'Clips keep their sound.',
        ),
        if (widget.settings.value.remind)
          const _Reason(
            HeroIcons.bell,
            'Notifications',
            'Only for the daily reminder you set.',
          ),
      ],
    ),
    const SizedBox(height: 16),
    Text(
      'Said no to one? That’s fine. The app works without it and asks again '
      'when you need it.',
      style: ForgeType.ui(size: 13, color: context.forge.textTertiary),
    ),
  ];
}

class _Reason extends StatelessWidget {
  const _Reason(this.icon, this.title, this.reason);

  final HeroIcons icon;
  final String title, reason;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.primaryContainer,
        borderRadius: BorderRadius.circular(ForgeRadii.card),
      ),
      child: HeroIcon(icon, size: 22, color: context.colors.onPrimaryContainer),
    ),
    title: Text(title),
    subtitle: Text(reason),
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});

  final int count, current;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Page ${current + 1} of $count',
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == current ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == current
                  ? context.colors.primary
                  : context.colors.outline,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}
