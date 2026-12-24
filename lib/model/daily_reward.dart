/// Rules of the daily login reward. No storage or UI here, so it can be tested.
class DailyReward {
  const DailyReward._();

  /// Coins for day 1..7 of a streak. After day 7 the cycle starts again.
  static const List<int> coins = [10, 15, 20, 25, 30, 40, 60];

  /// Calendar day number of [date] (local date, unaffected by clock changes
  /// for summer time).
  static int dayNumber(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// The streak day (1..7) that can be claimed on [today], or null if today's
  /// reward is already taken. A missed day starts again at day 1.
  static int? claimableDay({
    required int today,
    required int? lastClaimDay,
    required int lastStreakDay,
  }) {
    if (lastClaimDay == null) return 1;
    if (today <= lastClaimDay) return null;
    if (today - lastClaimDay > 1) return 1;
    return lastStreakDay % coins.length + 1;
  }
}
