/// When the "today's puzzle is ready" reminder should fire.
class DailyReminder {
  DailyReminder._();

  /// Local hour of the reminder.
  static const int hour = 19;

  /// Booked ahead, and renewed whenever the game is opened. A player who stays
  /// away stops hearing from us after this many days.
  static const int days = 7;

  static List<DateTime> times(DateTime now, {required bool solvedToday}) {
    return [
      for (var i = solvedToday ? 1 : 0; i <= days; i++)
        DateTime(now.year, now.month, now.day + i, hour),
    ].where((time) => time.isAfter(now)).take(days).toList();
  }
}
