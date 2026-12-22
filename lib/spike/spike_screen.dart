import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../share/share_sheet.dart';
import 'spike_runner.dart';
import 'storage_check.dart';

/// REEL-3 test screen: runs the video engine checks on the phone, shows the report
/// with share and copy buttons, and plays the joined video. Temporary, replaced by the
/// real home screen in REEL-6.
class SpikeScreen extends StatefulWidget {
  const SpikeScreen({super.key});

  @override
  State<SpikeScreen> createState() => _SpikeScreenState();
}

class _SpikeScreenState extends State<SpikeScreen> {
  final _lines = <String>[];
  final _storage = StorageCheck();
  String _ticket = 'REEL-3';
  SpikeRunner? _runner;
  bool _running = false;
  VideoPlayerController? _player;

  Future<void> _run({bool pick = false}) async {
    var sources = <String>[];
    if (pick) {
      final picked = await ImagePicker().pickMultiVideo(limit: 5);
      if (picked.isEmpty) return;
      sources = picked.map((f) => f.path).toList();
    }
    await _player?.dispose();
    setState(() {
      _player = null;
      _lines.clear();
      _running = true;
      _ticket = 'REEL-3';
    });
    final runner = SpikeRunner((line) => setState(() => _lines.add(line)));
    _runner = runner;
    try {
      await runner.run(sources: sources);
    } catch (e, s) {
      setState(() => _lines.addAll(['\nRESULT: FAIL, exception', '$e', '$s']));
    }
    final output = runner.output;
    VideoPlayerController? player;
    if (output != null) {
      player = VideoPlayerController.file(File(output));
      await player.initialize();
      await player.setLooping(true);
    }
    setState(() {
      _running = false;
      _player = player;
    });
  }

  /// Runs one REEL-4 storage step and plays the clip it ended with, if any.
  Future<void> _runStorage(
    Future<String?> Function(void Function(String) log) step,
  ) async {
    await _player?.dispose();
    setState(() {
      _player = null;
      _runner = null;
      _lines.clear();
      _running = true;
      _ticket = 'REEL-4';
    });
    VideoPlayerController? player;
    try {
      final path = await step((line) => setState(() => _lines.add(line)));
      if (path != null) {
        player = VideoPlayerController.file(File(path));
        await player.initialize();
        await player.setLooping(true);
      }
    } catch (e, s) {
      setState(() => _lines.addAll(['\nRESULT: FAIL, exception', '$e', '$s']));
    }
    setState(() {
      _running = false;
      _player = player;
    });
  }

  Future<void> _saveMine() async {
    final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (picked == null) return;
    await _runStorage((log) => _storage.saveMine(picked.path, log));
  }

  String get _report => _lines.join('\n');

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _report));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Report copied')));
  }

  Future<void> _shareReport() =>
      ShareSheet.shareText(_report, subject: '$_ticket report');

  Future<void> _shareVideo() async {
    final output = _runner?.output;
    if (output == null) return;
    await ShareSheet.shareVideo(output, subject: 'REEL-3 joined video');
  }

  @override
  void dispose() {
    _player?.dispose();
    _storage.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phone checks'),
        actions: [
          IconButton(
            tooltip: 'Share report',
            onPressed: _lines.isEmpty || _running ? null : _shareReport,
            icon: const Icon(Icons.share),
          ),
          IconButton(
            tooltip: 'Share video',
            onPressed: _runner?.output == null || _running ? null : _shareVideo,
            icon: const Icon(Icons.movie),
          ),
          IconButton(
            tooltip: 'Copy report',
            onPressed: _lines.isEmpty || _running ? null : _copy,
            icon: const Icon(Icons.copy),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _running ? null : _run,
                      child: const Text('Run with test clips'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _running ? null : () => _run(pick: true),
                      child: const Text('Run with my videos'),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: _running
                        ? null
                        : () => _runStorage(_storage.run),
                    child: const Text('Check clip storage'),
                  ),
                  OutlinedButton(
                    onPressed: _running ? null : _saveMine,
                    child: const Text('Save my video to today'),
                  ),
                  OutlinedButton(
                    onPressed: _running
                        ? null
                        : () => _runStorage(_storage.deleteToday),
                    child: const Text('Delete today'),
                  ),
                ],
              ),
            ),
            if (_running) const LinearProgressIndicator(),
            if (player != null)
              SizedBox(
                height: 240,
                child: GestureDetector(
                  onTap: () =>
                      player.value.isPlaying ? player.pause() : player.play(),
                  child: AspectRatio(
                    aspectRatio: player.value.aspectRatio,
                    child: VideoPlayer(player),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  _lines.isEmpty
                      ? 'Top row: the video engine. Below it: saving, '
                            'replacing and deleting a clip.'
                      : _lines.join('\n'),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
