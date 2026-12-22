import 'dart:io';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'app/keep_screen_on.dart';
import 'app/theme.dart';
import 'capture/capture.dart';
import 'clips/clip_database.dart';
import 'clips/clip_maker.dart';
import 'clips/clip_store.dart';
import 'clips/gallery.dart';
import 'home/home_screen.dart';
import 'reel/reel_maker.dart';
import 'video/video_engine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerForgeFontLicenses();

  const engine = VideoEngine();
  const gallery = Gallery();
  final documents = await getApplicationDocumentsDirectory();
  final store = ClipStore(
    db: ClipDatabase(driftDatabase(name: 'reelsmith')),
    folder: Directory('${documents.path}/clips'),
    gallery: gallery,
    engine: engine,
  );
  final temp = await getTemporaryDirectory();
  final capture = Capture(
    store: store,
    maker: ClipMaker(store: store, engine: engine, temp: temp),
    engine: engine,
    temp: temp,
  );
  final reelMaker = ReelMaker(
    store: store,
    engine: engine,
    gallery: gallery,
    folder: Directory('${temp.path}/reel'),
    keepScreenOn: keepScreenOn,
  );
  final version = (await PackageInfo.fromPlatform()).version;

  runApp(
    ReelsmithApp(
      home: HomeScreen(
        store: store,
        capture: capture,
        reelMaker: reelMaker,
        showChecks: kDebugMode || version.contains('-rc.'),
      ),
    ),
  );
}

class ReelsmithApp extends StatelessWidget {
  const ReelsmithApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) =>
      MaterialApp(title: 'Reelsmith', theme: reelsmithTheme(), home: home);
}
