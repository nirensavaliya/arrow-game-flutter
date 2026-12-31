import 'package:arrow/controller/app_language_controller.dart';
import 'package:arrow/localization/app_translations.dart';
import 'package:arrow/model/coin_rules.dart';
import 'package:arrow/model/daily_puzzle.dart';
import 'package:arrow/model/daily_reminder.dart';
import 'package:arrow/model/daily_reward.dart';
import 'package:arrow/model/play_streak.dart';
import 'package:arrow/screen/result/result_dialog.dart';
import 'package:arrow/services/force_update_service.dart';
import 'package:flutter/material.dart';
import 'package:arrow/screen/level/level_design.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('level curve', () {
    test('starts small and never gets easier', () {
      expect(LevelDesigns.arrowCountForLevel(1), 3);
      expect(LevelDesigns.arrowCountForLevel(5), lessThanOrEqualTo(10));
      expect(LevelDesigns.arrowCountForLevel(10), lessThanOrEqualTo(20));

      for (var level = 2; level <= 300; level++) {
        expect(
          LevelDesigns.arrowCountForLevel(level),
          greaterThanOrEqualTo(LevelDesigns.arrowCountForLevel(level - 1)),
          reason: 'level $level',
        );
      }
    });
  });

  group('level coins', () {
    test('grow slowly with the level', () {
      expect(CoinRules.levelReward(1), 5);
      expect(CoinRules.levelReward(11), 8);
      expect(CoinRules.levelReward(500), 15);
      expect(CoinRules.comboCap(1), 2);

      for (var level = 2; level <= 200; level++) {
        expect(
          CoinRules.levelReward(level),
          greaterThanOrEqualTo(CoinRules.levelReward(level - 1)),
        );
      }
    });
  });

  group('win screen ads', () {
    test('double once, then a few coins each', () {
      expect(CoinRules.adCoins(earned: 30, doubled: false), 30);
      expect(CoinRules.adCoins(earned: 60, doubled: true), 2);
    });
  });

  group('daily reward', () {
    int? day(int today, int? last, int streak) => DailyReward.claimableDay(
      today: today,
      lastClaimDay: last,
      lastStreakDay: streak,
    );

    test('streak rules', () {
      expect(day(100, null, 0), 1); // first time
      expect(day(100, 100, 3), isNull); // already claimed
      expect(day(99, 100, 3), isNull); // clock moved back
      expect(day(101, 100, 3), 4); // next day
      expect(day(101, 100, 7), 1); // cycle restarts
      expect(day(103, 100, 3), 1); // missed days
    });

    test('day number follows the calendar date', () {
      final a = DailyReward.dayNumber(DateTime(2026, 12, 31, 23, 59));
      final b = DailyReward.dayNumber(DateTime(2027, 1, 1, 0, 1));
      expect(b - a, 1);
    });
  });

  group('daily puzzle', () {
    test('a medium level, with a new layout every day', () {
      for (var day = 20000; day < 20030; day++) {
        expect(DailyPuzzle.levelFor(day), inInclusiveRange(8, 15));
        expect(
          DailyPuzzle.variantFor(day + 1),
          isNot(DailyPuzzle.variantFor(day)),
        );
      }
    });
  });

  test('daily reminder skips today once solved or already past', () {
    final noon = DateTime(2026, 12, 30, 12);
    final evening = DateTime(2026, 12, 30, 20);

    final open = DailyReminder.times(noon, solvedToday: false);
    expect(open.length, DailyReminder.days);
    expect(open.first, DateTime(2026, 12, 30, DailyReminder.hour));
    // Across the new year.
    expect(open[2], DateTime(2027, 1, 1, DailyReminder.hour));

    final solved = DailyReminder.times(noon, solvedToday: true);
    expect(solved.first, DateTime(2026, 12, 31, DailyReminder.hour));
    expect(solved.length, DailyReminder.days);

    final late = DailyReminder.times(evening, solvedToday: false);
    expect(late.first, DateTime(2026, 12, 31, DailyReminder.hour));
  });

  test('update is offered only to older versions', () {
    expect(ForceUpdateService.isOlder('1.0.9', '1.0.10'), isTrue);
    expect(ForceUpdateService.isOlder('1.0.9', '1.0.9'), isFalse);
    expect(ForceUpdateService.isOlder('1.1.0', '1.0.9'), isFalse);
  });

  test('play streak grows daily and ends after a missed day', () {
    int after(int today, int? last, int count) =>
        PlayStreak.afterPlaying(today: today, lastDay: last, count: count);
    int now(int today, int? last, int count) =>
        PlayStreak.current(today: today, lastDay: last, count: count);

    expect(after(100, null, 0), 1);
    expect(after(101, 100, 1), 2);
    expect(after(101, 101, 2), 2);
    expect(after(103, 101, 2), 1);

    expect(now(101, 100, 3), 3); // not played yet today
    expect(now(102, 100, 3), 0);
    expect(now(100, null, 0), 0);
  });

  test('a streak can be saved only the day after the missed one', () {
    bool can(int today, int? last, int count) =>
        PlayStreak.canSave(today: today, lastDay: last, count: count);

    expect(can(102, 100, 3), isTrue);
    expect(can(101, 100, 3), isFalse); // nothing missed yet
    expect(can(103, 100, 3), isFalse); // two days missed
    expect(can(102, 100, 1), isFalse);
    expect(can(102, null, 0), isFalse);
  });

  testWidgets('result buttons ignore taps for the first second', (tester) async {
    var next = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ResultDialog(
            won: true,
            stars: 3,
            primaryLabel: 'NEXT',
            secondaryLabel: 'AGAIN',
            title: 'Cleared',
            message: 'Done',
            onPrimary: () => next++,
            onSecondary: () {},
            onHome: () {},
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('NEXT'), warnIfMissed: false);
    await tester.pump();
    expect(next, 0);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    expect(next, 1);

    await tester.pumpWidget(const SizedBox());
  });

  group('language', () {
    test('follows the phone language', () {
      expect(AppLanguageController.languageForDevice('pt'), 'pt');
      expect(AppLanguageController.languageForDevice('in'), 'id');
      expect(AppLanguageController.languageForDevice('tl'), 'fil');
      expect(AppLanguageController.languageForDevice('fr'), 'en');
      expect(AppLanguageController.languageForDevice(null), 'en');
    });

    test('every language has every English text', () {
      final keys = AppTranslations().keys;
      final english = keys['en_US']!.keys.toSet();

      for (final entry in keys.entries) {
        expect(
          english.difference(entry.value.keys.toSet()),
          isEmpty,
          reason: entry.key,
        );
      }
    });
  });
}
