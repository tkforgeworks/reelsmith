import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// The camera as the camera screen needs it, so tests can do without one.
abstract interface class FilmCamera {
  /// Opens the camera, or opens it again. Asks for permission the first time.
  /// Throws a [CameraException] when it can't.
  Future<void> open();

  Future<void> close();

  /// Whether there is a front and a back camera to switch between.
  bool get canSwitch;

  /// Changes to the other side. Takes effect at the next [open].
  void switchSide();

  /// The live picture. Only while open.
  Widget preview();

  Future<void> startRecording();

  /// Returns the path of the recording.
  Future<String> stopRecording();
}

/// The phone's camera, through the `camera` package.
class PhoneCamera implements FilmCamera {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  CameraLensDirection _side = CameraLensDirection.back;
  Future<void> _last = Future.value();

  @override
  Future<void> open() => _inTurn(() async {
    await _close();
    _cameras = await availableCameras();
    if (_cameras.isEmpty) {
      throw CameraException('NoCamera', 'This phone reports no camera.');
    }
    final camera = _cameras.firstWhere(
      (c) => c.lensDirection == _side,
      orElse: () => _cameras.first,
    );
    try {
      await _start(camera, sound: true);
    } on CameraException catch (e) {
      // Without the microphone, clips are filmed silent.
      if (!e.code.startsWith('AudioAccess')) rethrow;
      await _start(camera, sound: false);
    }
  });

  Future<void> _start(CameraDescription camera, {required bool sound}) async {
    final controller = CameraController(
      camera,
      ResolutionPreset.veryHigh,
      enableAudio: sound,
    );
    try {
      await controller.initialize();
    } catch (_) {
      await controller.dispose();
      rethrow;
    }
    _controller = controller;
  }

  @override
  Future<void> close() => _inTurn(_close);

  Future<void> _close() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }

  @override
  bool get canSwitch =>
      _cameras.any((c) => c.lensDirection == CameraLensDirection.front) &&
      _cameras.any((c) => c.lensDirection == CameraLensDirection.back);

  @override
  void switchSide() => _side = _side == CameraLensDirection.back
      ? CameraLensDirection.front
      : CameraLensDirection.back;

  @override
  Widget preview() {
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      // Any width will do: the preview sets its own height, and the box
      // around it scales the result.
      child: SizedBox(width: 1000, child: CameraPreview(controller)),
    );
  }

  @override
  Future<void> startRecording() => _open.startVideoRecording();

  @override
  Future<String> stopRecording() async =>
      (await _open.stopVideoRecording()).path;

  CameraController get _open =>
      _controller ?? (throw CameraException('Closed', 'The camera is closed.'));

  /// Opens and closes one at a time, so a quick close can't leave the camera
  /// open behind it.
  Future<void> _inTurn(Future<void> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }
}
