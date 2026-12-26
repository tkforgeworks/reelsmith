import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Clip;
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../app/dates.dart';
import '../app/reel_progress.dart';
import '../clips/clip_database.dart';
import '../settings/shape_choice.dart' show shapeName, shapeRatio;
import '../share/share_sheet.dart';
import 'choose_days_screen.dart';
import 'reel_joiner.dart';
import 'reel_maker.dart';
import 'reel_plan.dart';
import 'reel_player.dart';

/// Makes a video: choose the days, wait for it, then play and share it.
class MakeVideoScreen extends StatefulWidget {
  const MakeVideoScreen({
    super.key,
    required this.maker,
    required this.clips,
    required this.shape,
    required this.today,
    this.share = ShareSheet.shareVideo,
  });

  final ReelMaker maker;

  /// Every clip of [shape] by day.
  final Map<String, Clip> clips;
  final ClipShape shape;
  final DateTime today;
  final Future<void> Function(String path) share;

  @override
  State<MakeVideoScreen> createState() => _MakeVideoScreenState();
}

enum _Step { choosing, making, saving, cancelling, done }

class _MakeVideoScreenState extends State<MakeVideoScreen> {
  var _step = _Step.choosing;
  var _choice = ReelChoice.all;
  late ReelPlan _plan = _planFor(_choice);

  /// Null until the phone has said how far it is.
  double? _progress;
  Reel? _reel;
  String? _error;

  ReelPlan _planFor(ReelChoice choice) =>
      ReelPlan.upTo(widget.today, choice, widget.clips);

  Future<void> _choose(ReelChoice choice) async {
    var plan = _planFor(choice);
    if (choice == ReelChoice.custom) {
      final days = await Navigator.of(context).push(
        MaterialPageRoute<(DateTime, DateTime)>(
          fullscreenDialog: true,
          builder: (_) =>
              ChooseDaysScreen(today: widget.today, clips: widget.clips),
        ),
      );
      if (days == null || !mounted) return;
      plan = ReelPlan.between(days.$1, days.$2, widget.clips);
    }
    setState(() {
      _choice = choice;
      _plan = plan;
      _error = null;
    });
  }

  Future<void> _make() async {
    setState(() {
      _step = _Step.making;
      _progress = null;
      _error = null;
    });
    Reel? reel;
    String? error;
    try {
      reel = await widget.maker.make(
        _plan.clips,
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
        onSaving: () {
          if (mounted && _step == _Step.making) {
            setState(() => _step = _Step.saving);
          }
        },
      );
    } on ReelCancelled {
      // Back to choosing.
    } on NoClipsLeft {
      error = 'The clips of these days are no longer on this phone.';
    } catch (e) {
      error = 'The video couldn’t be made: $e';
    }
    if (!mounted) return;
    setState(() {
      _reel = reel;
      _error = error;
      _step = reel == null ? _Step.choosing : _Step.done;
    });
  }

  void _cancel() {
    if (_step == _Step.cancelling) return;
    setState(() => _step = _Step.cancelling);
    // _make then ends and goes back to choosing.
    unawaited(widget.maker.cancel());
  }

  bool get _busy => switch (_step) {
    _Step.making || _Step.saving || _Step.cancelling => true,
    _Step.choosing || _Step.done => false,
  };

  Future<void> _share(Reel reel) async {
    try {
      await widget.share(reel.file.path);
    } on Exception catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Couldn’t share it: $e')));
    }
  }

  @override
  void dispose() {
    unawaited(widget.maker.cancel().then((_) => widget.maker.discard()));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reel = _reel;
    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          leading: _step == _Step.choosing
              ? IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const HeroIcon(HeroIcons.arrowLeft),
                )
              : IconButton(
                  tooltip: _busy ? 'Cancel' : 'Close',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const HeroIcon(HeroIcons.xMark),
                ),
          title: Text(switch (_step) {
            _Step.choosing => 'Make a video',
            _Step.done => 'Your video',
            _ => 'Making your video',
          }, style: context.text.titleMedium),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: _busy
                  ? _making(context)
                  : reel != null
                  ? _done(context, reel)
                  : _choosing(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page({required List<Widget> children, required Widget bottom}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: bottom,
          ),
        ],
      );

  Widget _choosing(BuildContext context) {
    final c = context.colors;
    final count = _plan.clips.length;
    final error = _error;
    return _page(
      children: [
        const ForgeMonoLabel('Range', size: 12),
        const SizedBox(height: 8),
        _Card(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            children: [
              for (final choice in ReelChoice.values) ...[
                _Option(
                  label: choice.label,
                  selected: choice == _choice,
                  onTap: () => _choose(choice),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 6),
              Text.rich(
                count == 0
                    ? const TextSpan(text: 'No clips in these days')
                    : TextSpan(
                        children: [
                          TextSpan(
                            text: countDays(count),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          TextSpan(
                            text: ', about ${reelLength(count)} of video',
                          ),
                        ],
                      ),
                textAlign: TextAlign.center,
                style: context.text.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                _rangeText(),
                textAlign: TextAlign.center,
                style: ForgeType.serif(
                  size: 14,
                  italic: true,
                  color: c.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: c.surfaceContainer,
            borderRadius: BorderRadius.circular(ForgeRadii.card),
          ),
          child: Text(
            '${shapeName(widget.shape)} ${shapeRatio(widget.shape)}, '
            'the same as every clip.',
            style: context.text.bodyMedium,
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 14),
          ForgeErrorCard(message: error),
        ],
      ],
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: count == 0 ? null : _make,
            child: Text(
              count == 0
                  ? 'Make a video'
                  : count < 60
                  ? 'Make a $count-second video'
                  : 'Make a ${reelLength(count)} video',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Each clip keeps its sound. The video is saved on this phone only.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(
              color: context.forge.textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  String _rangeText() {
    final empty = _plan.emptyDays;
    return '${dateRange(_plan.from, _plan.to, today: widget.today)}.'
        '${empty == 0 || _plan.clips.isEmpty
            ? ''
            : empty == 1
            ? ' 1 empty day is skipped.'
            : ' $empty empty days are skipped.'}';
  }

  Widget _making(BuildContext context) {
    final count = _plan.clips.length;
    return _page(
      children: [
        ForgeMonoLabel('${_choice.label} · ${countDays(count)}', size: 12),
        const SizedBox(height: 8),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              switch (_step) {
                _Step.saving => const ReelProgress(
                  label: 'Saving to your gallery',
                ),
                _Step.cancelling => const ReelProgress(label: 'Cancelling'),
                _ => ReelProgress(
                  label:
                      'Day ${min(count, ((_progress ?? 0) * count).floor() + 1)} '
                      'of $count',
                  value: _progress,
                ),
              },
              const SizedBox(height: 14),
              Text(
                'Joining the seconds, sound included. Keep the app open until '
                'it’s done.',
                style: ForgeType.serif(
                  size: 14,
                  italic: true,
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
      bottom: OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: _step == _Step.cancelling ? null : _cancel,
        child: const Text('Cancel'),
      ),
    );
  }

  Widget _done(BuildContext context, Reel reel) {
    final c = context.colors;
    final missing = reel.missing;
    return _page(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 480),
            child: ReelPlayer(
              video: reel.file,
              aspectRatio: widget.shape.aspectRatio,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _Card(
          child: Row(
            children: [
              HeroIcon(
                reel.inGallery
                    ? HeroIcons.checkCircle
                    : HeroIcons.exclamationTriangle,
                color: reel.inGallery ? c.primary : context.forge.warning,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reel.inGallery
                          ? 'Saved to your gallery'
                          : 'Not saved to your gallery. Share it to keep it.',
                      style: context.text.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    ForgeMonoLabel(
                      '${dateRange(_plan.from, _plan.to, today: widget.today)}'
                      ' · ${reel.seconds < 60 ? '${reel.seconds} s' : reelLength(reel.seconds)}',
                      size: 12,
                    ),
                    if (missing > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${missing == 1 ? '1 day was' : '$missing days were'} '
                        'skipped: the clip is no longer on this phone.',
                        style: context.text.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
      bottom: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => _share(reel),
              icon: const HeroIcon(HeroIcons.share, size: 20),
              label: const Text('Share'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.colors.surfaceContainerLowest,
      border: Border.all(color: context.colors.outline),
      borderRadius: BorderRadius.circular(ForgeRadii.card),
    ),
    child: child,
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(240, 48),
          backgroundColor: selected ? c.primaryContainer : null,
          foregroundColor: selected ? c.onPrimaryContainer : c.onSurface,
          side: BorderSide(
            color: selected ? c.primary : c.outline,
            width: selected ? 2 : 1,
          ),
          textStyle: context.text.titleSmall?.copyWith(
            fontSize: 15,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        onPressed: onTap,
        child: Text(label),
      ),
    );
  }
}
