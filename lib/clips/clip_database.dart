import 'package:drift/drift.dart';

part 'clip_database.g.dart';

/// The shape of a clip's frame. A video joins clips of one shape only.
enum ClipShape {
  portrait(1080, 1920),
  landscape(1920, 1080);

  const ClipShape(this.width, this.height);

  /// Frame size of a finished clip, in pixels.
  final int width, height;

  double get aspectRatio => width / height;
}

/// Where a clip came from: filmed in the app or imported from the gallery.
enum ClipSource { camera, gallery }

/// The index of saved clips: at most one per day and shape.
///
/// Dates are ISO text so they sort as strings. [day] is the calendar day the
/// clip stands for (`YYYY-MM-DD`, see [dayKey]). [filmedAt] is the phone's
/// local time when it was filmed, without a time zone, so it still reads the
/// same after travelling. [createdAt] and [updatedAt] are UTC.
class Clips extends Table {
  TextColumn get day => text()();
  TextColumn get shape => textEnum<ClipShape>()();

  /// File names inside the clip folder, not full paths: Android may move the
  /// app's data folder.
  TextColumn get fileName => text()();

  /// Null when no thumbnail could be made.
  TextColumn get thumbnailName => text().nullable()();
  TextColumn get source => textEnum<ClipSource>()();

  /// Null when an imported video doesn't say.
  TextColumn get filmedAt => text().nullable()();

  /// The copy in the phone's gallery, or null when it couldn't be saved.
  TextColumn get galleryUri => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {day, shape};
}

@DriftDatabase(tables: [Clips])
class ClipDatabase extends _$ClipDatabase {
  ClipDatabase(super.executor);

  /// Bump with every table change and add an upgrade step. Never edit a
  /// released step: phones upgrade through each one in order.
  @override
  int get schemaVersion => 1;
}

/// [date]'s calendar day as stored in [Clips.day].
String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
