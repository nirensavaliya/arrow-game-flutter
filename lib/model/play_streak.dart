/// Days in a row with at least one cleared level or puzzle. No storage or UI
/// here, so it can be tested.
class PlayStreak {
  const PlayStreak._();

  /// The streak still alive on [today]: kept until a whole day is missed.
  static int current({
    required int today,
    required int? lastDay,
    required int count,
  }) {
    if (lastDay == null || today - lastDay > 1) return 0;
    return count;
  }

  /// True when only yesterday was missed, so a streak worth keeping can still
  /// be saved.
  static bool canSave({
    required int today,
    required int? lastDay,
    required int count,
  }) {
    return lastDay != null && today - lastDay == 2 && count >= 2;
  }

  /// The streak after clearing something on [today].
  static int afterPlaying({
    required int today,
    required int? lastDay,
    required int count,
  }) {
    if (lastDay == null || today - lastDay > 1) return 1;
    if (today <= lastDay) return count;
    return count + 1;
  }
}
