/// Which board is today's daily puzzle. No storage or UI, so it can be tested.
class DailyPuzzle {
  const DailyPuzzle._();

  /// Difficulty of the day: a medium level, 8 to 15.
  static int levelFor(int day) => 8 + day % 8;

  /// Layout number of the day. Far above the numbers restarts use, so the
  /// board never repeats a normal level's layout.
  static int variantFor(int day) => 1000 + day;
}
