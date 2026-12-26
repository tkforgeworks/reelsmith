import 'package:reelsmith/clips/clip_database.dart';

/// A portrait clip for each of [days], by day.
Map<String, Clip> clipsOn(Iterable<DateTime> days) => {
  for (final day in days)
    dayKey(day): Clip(
      day: dayKey(day),
      shape: ClipShape.portrait,
      fileName: '${dayKey(day)}.mp4',
      source: ClipSource.camera,
      createdAt: '2026-12-01T00:00:00.000Z',
      updatedAt: '2026-12-01T00:00:00.000Z',
    ),
};
