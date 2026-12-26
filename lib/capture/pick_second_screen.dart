import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';
import 'package:video_player/video_player.dart';

import '../app/reel_progress.dart';
import '../app/theme.dart';
import '../clips/clip_database.dart' show ClipShape;
import '../home/sound_toggle.dart';
import '../video/video_engine.dart';
import 'film_strip.dart';
import 'framing.dart';

/// Gets the frame of a video at a moment. Throws if it can't be read.
typedef FrameReader = Future<ImageProvider> Function(
  int timeMs, {
  required bool exact,
});

/// Saves the second from [startMs], showing the part of the video in [crop]
/// (see [Framing.crop]), or the middle when that's null. Returns what went
/// wrong, or null.
typedef SaveSecond = Future<String?> Function(int startMs, Rect? crop);

/// Picks which second of [video] to keep, with that second playing in a loop,
/// and which part of the picture, by pinching and dragging it.
/// Pops true once it's saved.
class PickSecondScreen extends StatefulWidget {
  const PickSecondScreen({
    super.key,
    required this.video,
    required this.durationMs,
    required this.stamp,
    required this.shape,
    required this.readFrame,
    required this.onSave,
  });

  final File video;
  final int durationMs;

  /// The date stamp the clip will get, or null for none.
  final String? stamp;
  final ClipShape shape;
  final FrameReader readFrame;

  final SaveSecond onSave;

  @override
  State<PickSecondScreen> createState() => _PickSecondScreenState();
}

class _PickSecondScreenState extends State<PickSecondScreen> {
  late final _player = VideoPlayerController.file(
    widget.video,
    videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
  );
  late final AppLifecycleListener _lifecycle;
  late final int _lastStartMs = math.max(0, widget.durationMs - 1000);
  late int _startMs = middleSecondMs(widget.durationMs);

  /// One frame per second, within reason.
  late final _frames = List<ImageProvider?>.filled(
    (widget.durationMs / 1000).ceil().clamp(8, 40),
    null,
  );

  static const _slowFrame = Duration(milliseconds: 300);

  Timer? _loop;
  bool _ready = false, _failed = false, _muted = true;
  bool _dragging = false, _hidden = false, _saving = false;
  bool _seeking = false, _checking = false;
  String? _error, _frameError;

  /// Null until the picture is moved: the clip then shows the middle.
  Framing? _framing;

  /// The framing and the place of the fingers when a pinch or drag started.
  late Framing _framingFrom;
  late Offset _pinchFrom;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _hidden = true;
        _stop();
      },
      onShow: () {
        _hidden = false;
        _play();
      },
    );
    unawaited(_start());
    unawaited(_readFrames());
  }

  Future<void> _start() async {
    try {
      await _player.initialize();
      await _player.setVolume(0);
      if (!mounted) return;
      setState(() => _ready = true);
      _play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _readFrames() async {
    // Key frames first, because they fill the strip quickly. Then the exact
    // ones, which matter when a video has few key frames, unless this phone
    // takes too long over them.
    for (final exact in [false, true]) {
      for (var i = 0; i < _frames.length; i++) {
        final clock = Stopwatch()..start();
        final timeMs = ((i + 0.5) * widget.durationMs / _frames.length).round();
        ImageProvider? frame;
        try {
          frame = await widget.readFrame(timeMs, exact: exact);
        } on Exception catch (e) {
          _frameError = '$e';
        }
        if (!mounted) return;
        if (frame != null) setState(() => _frames[i] = frame);
        if (exact && (_saving || frame == null || clock.elapsed > _slowFrame)) {
          return;
        }
      }
      if (_frames.every((f) => f == null)) {
        // Shows why, instead of leaving an empty strip.
        setState(() {});
        return;
      }
    }
  }

  /// Plays the kept second, over and over.
  void _play() {
    _loop?.cancel();
    if (!mounted || !_ready || _dragging || _hidden || _saving) return;
    unawaited(_player.seekTo(Duration(milliseconds: _startMs)));
    unawaited(_player.play());
    _loop = Timer.periodic(
      const Duration(milliseconds: 30),
      (loop) => unawaited(_replayAtEnd(loop)),
    );
  }

  /// Starts over once the kept second has really been shown. Counting a second
  /// from the seek would cut it short by the time the seek takes.
  Future<void> _replayAtEnd(Timer loop) async {
    if (_checking) return;
    _checking = true;
    final Duration? position;
    try {
      position = await _player.position;
    } finally {
      _checking = false;
    }
    if (!mounted || !loop.isActive || position == null) return;
    final end = math.min(
      _startMs + 1000,
      // The last position reported can fall just short of the duration.
      _player.value.duration.inMilliseconds - 20,
    );
    if (position.inMilliseconds >= end) _play();
  }

  void _stop() {
    _loop?.cancel();
    if (_ready) unawaited(_player.pause());
  }

  void _setDragging(bool dragging) {
    _dragging = dragging;
    dragging ? _stop() : _play();
  }

  void _move(int startMs) {
    setState(() => _startMs = startMs.clamp(0, _lastStartMs));
    _dragging ? unawaited(_showStart()) : _play();
  }

  /// Shows the frame under the finger. Moves made while the player is still
  /// seeking are skipped, except the last one.
  Future<void> _showStart() async {
    if (_seeking || !_ready) return;
    _seeking = true;
    var shown = -1;
    while (mounted && _dragging && shown != _startMs) {
      shown = _startMs;
      await _player.seekTo(Duration(milliseconds: shown));
    }
    _seeking = false;
  }

  Framing get _middle =>
      Framing.middle(_player.value.size, widget.shape.aspectRatio);

  void _startPinch(Offset at) {
    _framingFrom = _framing ?? _middle;
    _pinchFrom = at;
  }

  void _pinch(double scale, Offset at) {
    if (_saving) return;
    final framing = _framingFrom.pinched(
      scale: scale,
      from: _pinchFrom,
      to: at,
    );
    setState(() => _framing = framing.crop == _middle.crop ? null : framing);
  }

  void _toggleSound() {
    setState(() => _muted = !_muted);
    unawaited(_player.setVolume(_muted ? 0 : 1));
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    _stop();
    final error = await widget.onSave(_startMs, _framing?.crop);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
    _play();
  }

  @override
  void dispose() {
    _loop?.cancel();
    _lifecycle.dispose();
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: captureTheme(),
    child: PopScope(
      canPop: !_saving,
      child: Builder(builder: _screen),
    ),
  );

  Widget _screen(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 64,
      titleSpacing: 4,
      leading: IconButton(
        tooltip: 'Back',
        onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
        icon: const HeroIcon(HeroIcons.arrowLeft),
      ),
      title: Text(
        'Pick the second',
        style: ForgeType.ui(
          size: 20,
          weight: FontWeight.w600,
          color: context.colors.onSurface,
        ),
      ),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            // Leaves room for the strip below it.
                            maxHeight: (constraints.maxHeight - 190).clamp(
                              180,
                              480,
                            ),
                          ),
                          child: Center(child: _preview(context)),
                        ),
                        const SizedBox(height: 14),
                        ..._strip(context),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(17, 12, 17, 24),
                child: _footer(context),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _preview(BuildContext context) => AspectRatio(
    aspectRatio: widget.shape.aspectRatio,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(ForgeRadii.card),
      child: ColoredBox(
        color: context.colors.surfaceContainerHighest,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_ready) LayoutBuilder(builder: _picture),
            if (_framing != null && !_saving)
              Align(
                alignment: Alignment.topRight,
                child: IconButton.filled(
                  tooltip: 'Undo the crop',
                  onPressed: () => setState(() => _framing = null),
                  icon: const HeroIcon(HeroIcons.arrowUturnLeft, size: 18),
                ),
              ),
            if (_failed)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'This video can’t be played here, but you can still try '
                    'to save it.',
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium,
                  ),
                ),
              ),
            if (widget.stamp case final stamp?)
              Positioned(
                right: 8,
                bottom: 8,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      borderRadius: BorderRadius.circular(ForgeRadii.tag),
                    ),
                    child: Text(
                      stamp,
                      style: ForgeType.mono(
                        size: 11,
                        letterSpacing: 0,
                        color: context.colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  /// The video, cropped the way the saved clip will be. Pinching and dragging
  /// changes the crop, a tap switches the sound.
  Widget _picture(BuildContext context, BoxConstraints constraints) {
    final box = constraints.biggest;
    final crop = (_framing ?? _middle).crop;
    final width = box.width / crop.width, height = box.height / crop.height;
    Offset inBox(Offset at) => Offset(at.dx / box.width, at.dy / box.height);
    return RawGestureDetector(
      gestures: {
        ScaleGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<ScaleGestureRecognizer>(
              ScaleGestureRecognizer.new,
              (recognizer) => recognizer
                // Notices a drag before the page starts to scroll, where it
                // can.
                ..gestureSettings = const DeviceGestureSettings(touchSlop: 3.5)
                ..onStart = ((d) => _startPinch(inBox(d.localFocalPoint)))
                ..onUpdate = ((d) => _pinch(d.scale, inBox(d.localFocalPoint))),
            ),
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: -crop.left * width,
            top: -crop.top * height,
            width: width,
            height: height,
            child: VideoPlayer(_player),
          ),
          SoundToggle(muted: _muted, onTap: _toggleSound),
        ],
      ),
    );
  }

  List<Widget> _strip(BuildContext context) {
    final quiet = context.colors.onSurfaceVariant;
    Widget step(HeroIcons icon, String tooltip, int ms) => IconButton(
      tooltip: tooltip,
      onPressed: _saving ? null : () => _move(_startMs + ms),
      icon: HeroIcon(icon, size: 20),
    );
    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [
          ForgeMonoLabel('Pinch or drag to crop', size: 12, color: quiet),
          ForgeMonoLabel(
            'Start ${clock(_startMs, tenths: true)}',
            size: 12,
            color: context.colors.onPrimaryContainer,
          ),
        ],
      ),
      const SizedBox(height: 14),
      IgnorePointer(
        ignoring: _saving,
        child: FilmStrip(
          durationMs: widget.durationMs,
          startMs: _startMs,
          frames: _frames,
          onChanged: _move,
          onDragging: _setDragging,
        ),
      ),
      if (_frameError != null && _frames.every((f) => f == null)) ...[
        const SizedBox(height: 10),
        Text(
          'The film strip couldn’t be loaded, but you can still pick a '
          'second. ($_frameError)',
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
          style: ForgeType.ui(size: 13, color: quiet),
        ),
      ],
      const SizedBox(height: 6),
      Row(
        children: [
          ForgeMonoLabel('0:00', size: 12, color: quiet),
          const Spacer(),
          step(HeroIcons.chevronLeft, 'A little earlier', -100),
          step(HeroIcons.chevronRight, 'A little later', 100),
          const Spacer(),
          ForgeMonoLabel(clock(widget.durationMs), size: 12, color: quiet),
        ],
      ),
    ];
  }

  Widget _footer(BuildContext context) {
    final error = _error;
    if (_saving) return const ReelProgress(label: 'Saving your clip…');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          Text(
            error,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: ForgeType.ui(color: context.colors.error),
          ),
          const SizedBox(height: 12),
        ],
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            textStyle: context.text.labelLarge?.copyWith(fontSize: 15),
          ),
          onPressed: _save,
          child: const Text('Save this second'),
        ),
      ],
    );
  }
}
