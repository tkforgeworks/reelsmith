import '../app/dates.dart';

/// Whether an imported video may fill a day.
enum ImportVerdict {
  /// It was taken that day.
  matches,

  /// It was taken on another day, the only one it can fill.
  otherDay,

  /// Its date is still to come, so the phone's or the file's clock is wrong.
  future,

  /// It doesn't say when it was taken. The user decides.
  undated,
}

/// A dated video only fills the day it was taken, so one long video can't be
/// cut up to fill many days. A nudge, not a lock: a file's date can be edited.
ImportVerdict judgeImport({
  required DateTime day,
  required DateTime? takenAt,
  required DateTime today,
}) {
  if (takenAt == null) return ImportVerdict.undated;
  final taken = dateOnly(takenAt);
  if (taken.isAfter(today)) return ImportVerdict.future;
  return taken == dateOnly(day)
      ? ImportVerdict.matches
      : ImportVerdict.otherDay;
}
