import 'dart:async';

import 'package:camera/camera.dart' show CameraException;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:heroicons/heroicons.dart';

import '../app/dates.dart';
import '../app/theme.dart';
import '../clips/clip_database.dart' show ClipShape;
import '../settings/shape_choice.dart' show shapeRatio;
import 'film_camera.dart';
import 'film_strip.dart';

/// Films today's clip, or hands over to the gallery. Pops when a clip is
/// saved.
class CameraScreen extends StatefulWidget {
  const CameraScreen({
    super.key,
    required this.camera,
    required this.day,
    required this.shape,
    required this.onFilmed,
    required this.onImport,
  });

  final FilmCamera camera;
  final DateTime day;
  final ClipShape shape;

  /// Takes the recording further. Returns whether a clip was saved; if not,
  /// the camera opens again.
  final Future<bool> Function(String video) onFilmed;

  /// The same for a video from the gallery.
  final Future<bool> Function() onImport;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

enum _Status { opening, ready, recording, finishing, failed }

class _CameraScreenState extends State<CameraScreen> {
  /// Enough to always have a full second to keep.
  static const _shortest = Duration(milliseconds: 1500);
  static const _tick = Duration(milliseconds: 100);

  late final AppLifecycleListener _lifecycle;
  _Status _status = _Status.opening;
  String? _notice;
  Timer? _timer;
  Duration _filmed = Duration.zero;
  bool _stopWanted = false;

  /// Whether another screen has taken over, or the app is in the background.
  bool _covered = false, _hidden = false;

  @override
  void initState() {
    super.initState();
    // Not on pause: the permission question pauses the app too.
    _lifecycle = AppLifecycleListener(onHide: _hide, onShow: _show);
    unawaited(_open());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    if (widget.shape == ClipShape.landscape) _turnScreen(sideways: false);
    unawaited(widget.camera.close());
    super.dispose();
  }

  /// Landscape clips are filmed with the phone on its side, even when it's
  /// set not to rotate. Every other screen follows the phone.
  void _turnScreen({required bool sideways}) => unawaited(
    SystemChrome.setPreferredOrientations([
      if (sideways) ...[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
    ]),
  );

  Future<void> _open() async {
    if (_covered || _hidden) return;
    if (widget.shape == ClipShape.landscape) _turnScreen(sideways: true);
    setState(() => _status = _Status.opening);
    try {
      await widget.camera.open();
      if (!mounted || _covered || _hidden) return;
      setState(() => _status = _Status.ready);
    } on Exception catch (e) {
      _fail(e);
    }
  }

  void _fail(Exception e) {
    if (!mounted || _covered || _hidden) return;
    _timer?.cancel();
    setState(() {
      _status = _Status.failed;
      _notice = switch (e) {
        CameraException(:final code) when code.startsWith('CameraAccess') =>
          'Reelsmith needs the camera to film. Allow it in your phone’s '
              'settings for Reelsmith, or import a video instead.',
        CameraException(:final code, :final description) =>
          'The camera didn’t work. You can still import a video. '
              '($code: $description)',
        _ => 'The camera didn’t work. You can still import a video. ($e)',
      };
    });
  }

  void _hide() {
    _hidden = true;
    _timer?.cancel();
    if (_status == _Status.recording) {
      _notice = 'Filming stopped when you left the app.';
    }
    if (!_covered) {
      setState(() => _status = _Status.opening);
      unawaited(widget.camera.close());
    }
  }

  void _show() {
    _hidden = false;
    unawaited(_open());
  }

  void _tapRecord() {
    if (_status == _Status.ready) {
      unawaited(_record());
    } else if (_status == _Status.recording) {
      _stopWanted = true;
      if (_filmed >= _shortest) unawaited(_finish());
    }
  }

  Future<void> _record() async {
    setState(() {
      _status = _Status.recording;
      _notice = null;
      _filmed = Duration.zero;
      _stopWanted = false;
    });
    try {
      await widget.camera.startRecording();
    } on Exception catch (e) {
      _fail(e);
      return;
    }
    if (!mounted || _hidden) return;
    _timer = Timer.periodic(_tick, (timer) {
      setState(() => _filmed = _tick * timer.tick);
      if (_stopWanted && _filmed >= _shortest) unawaited(_finish());
    });
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() => _status = _Status.finishing);
    final String video;
    try {
      video = await widget.camera.stopRecording();
    } on Exception catch (e) {
      _fail(e);
      return;
    }
    if (mounted) await _handOver(() => widget.onFilmed(video));
  }

  /// Lets go of the camera while another screen works on a clip.
  Future<void> _handOver(Future<bool> Function() next) async {
    setState(() {
      _covered = true;
      _notice = null;
      _status = _Status.opening;
    });
    if (widget.shape == ClipShape.landscape) _turnScreen(sideways: false);
    await widget.camera.close();
    final saved = await next();
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
      return;
    }
    _covered = false;
    await _open();
  }

  void _switchSide() {
    widget.camera.switchSide();
    unawaited(_open());
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: captureTheme(),
    child: AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Builder(builder: _screen),
    ),
  );

  Widget _screen(BuildContext context) {
    final showsPicture =
        _status == _Status.ready || _status == _Status.recording;
    // Shows what the clip will show, no more.
    final picture = AspectRatio(
      aspectRatio: widget.shape.aspectRatio,
      child: showsPicture ? widget.camera.preview() : null,
    );
    if (widget.shape == ClipShape.landscape &&
        MediaQuery.orientationOf(context) == Orientation.landscape) {
      return Scaffold(body: _sideways(context, picture));
    }
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            bottom: false,
            child: Align(
              alignment: widget.shape == ClipShape.portrait
                  ? Alignment.topCenter
                  : Alignment.center,
              child: picture,
            ),
          ),
          Column(
            children: [
              _topBar(context),
              Expanded(child: Center(child: _message(context))),
              _controls(context),
            ],
          ),
        ],
      ),
    );
  }

  /// The phone on its side: the buttons go beside the picture.
  Widget _sideways(BuildContext context, Widget picture) => Row(
    children: [
      Expanded(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(child: picture),
            Column(
              children: [
                _topBar(context),
                Expanded(child: Center(child: _message(context))),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: _hint(context),
                ),
              ],
            ),
          ],
        ),
      ),
      SafeArea(
        left: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: _buttons(context).reversed.toList(),
          ),
        ),
      ),
    ],
  );

  Widget _topBar(BuildContext context) {
    final day = widget.day;
    return ColoredBox(
      color: context.colors.surface.withValues(alpha: 0.55),
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(
            children: [
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Close camera',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const HeroIcon(HeroIcons.xMark),
              ),
              Expanded(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      borderRadius: BorderRadius.circular(ForgeRadii.tag),
                    ),
                    child: _mono(
                      context,
                      '${longDate(day).substring(0, 3)} ${day.day} '
                      '${monthName(day).substring(0, 3)} · '
                      '${shapeRatio(widget.shape)}',
                      12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 56),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mono(BuildContext context, String text, double size) => Text(
    text.toUpperCase(),
    textAlign: TextAlign.center,
    style: ForgeType.mono(
      size: size,
      letterSpacing: 0.8,
      color: context.colors.onSurface,
    ),
  );

  Widget? _message(BuildContext context) {
    final notice = _notice;
    if (notice == null) return null;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(16),
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: context.colors.surface.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(ForgeRadii.card),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              notice,
              textAlign: TextAlign.center,
              style: ForgeType.ui(size: 15, color: context.colors.onSurface),
            ),
            if (_status == _Status.failed) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  _notice = null;
                  unawaited(_open());
                },
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hint(BuildContext context) => _mono(
    context,
    _status == _Status.recording
        ? '${clock(_filmed.inMilliseconds)} · Tap to stop'
        : 'Tap to start · Tap again to stop',
    13,
  );

  Widget _controls(BuildContext context) => ColoredBox(
    color: context.colors.surface.withValues(alpha: 0.6),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 28),
        child: Column(
          children: [
            _hint(context),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 424),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: _buttons(context),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Gallery, record and switch.
  List<Widget> _buttons(BuildContext context) {
    final recording = _status == _Status.recording;
    final idle = _status == _Status.ready || _status == _Status.failed;
    return [
      SizedBox.square(
        dimension: 52,
        child: recording
            ? null
            : IconButton(
                tooltip: 'Import from gallery',
                onPressed: idle
                    ? () => unawaited(_handOver(widget.onImport))
                    : null,
                style: IconButton.styleFrom(
                  side: BorderSide(color: context.colors.onSurface, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ForgeRadii.card),
                  ),
                ),
                icon: const HeroIcon(HeroIcons.photo),
              ),
      ),
      _RecordButton(
        recording: recording,
        onTap: recording || _status == _Status.ready ? _tapRecord : null,
      ),
      SizedBox.square(
        dimension: 52,
        child: recording || !widget.camera.canSwitch
            ? null
            : IconButton(
                tooltip: 'Switch camera',
                onPressed: idle ? _switchSide : null,
                style: IconButton.styleFrom(
                  backgroundColor: context.colors.onSurface.withValues(
                    alpha: 0.18,
                  ),
                ),
                icon: const HeroIcon(HeroIcons.arrowPath),
              ),
      ),
    ];
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.recording, required this.onTap});

  final bool recording;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: recording ? 'Stop' : 'Record',
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Container(
          width: 80,
          height: 80,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            // Lets the whole circle take the tap.
            color: context.colors.surface.withValues(alpha: 0.01),
            shape: BoxShape.circle,
            border: Border.all(color: context.colors.onSurface, width: 4),
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: recording ? 32 : 62,
            height: recording ? 32 : 62,
            decoration: BoxDecoration(
              color: ForgeBrand.forgeRed,
              borderRadius: BorderRadius.circular(recording ? 6 : 31),
            ),
          ),
        ),
      ),
    ),
  );
}
