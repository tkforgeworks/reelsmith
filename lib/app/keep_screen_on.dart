import 'package:flutter/services.dart';

/// Stops the screen from switching itself off while the app is open, until
/// it's called with false (android/.../MainActivity.kt).
Future<void> keepScreenOn(bool on) =>
    const MethodChannel('reelsmith/screen').invokeMethod<void>('keepOn', on);
