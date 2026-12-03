import 'package:flutter/material.dart';

import '../core/categories.dart';
import '../core/formatters.dart';
import '../models/day_record.dart';
import '../models/expense.dart';
import '../models/insight.dart';
import '../models/month_income.dart';
import 'analytics_service.dart';

/// Pure Dart engine evaluating 7 spending insight rules sorted by severity (max 5).
abstract final class InsightsService {
  static const int maxInsights = 5;

  static List<Insight> generate(
    Map<String, DayRecord> daysMap,
    Map<String, MonthIncome> monthsMap, {
    DateTime? now,
  }) {
    final DateTime reference = now ?? DateTime.now();
    final DateTime today = DateTime(
      reference.year,
      reference.month,
      reference.day,
    );
    final String currMonthKey = Formatters.monthKey(today);
    final DateTime prevMonthDate = DateTime(today.year, today.month - 1, 1);
    final String prevMonthKey = Formatters.monthKey(prevMonthDate);

    final List<Insight> results = <Insight>[];

    final Insight? r1 = _ruleCategoryDelta(daysMap, currMonthKey, prevMonthKey);
    if (r1 != null) results.add(r1);

    final Insight? r2 = _ruleTopCategoryShare(daysMap, currMonthKey);
    if (r2 != null) results.add(r2);

    final Insight? r3 = _ruleBiggestDay(daysMap, currMonthKey);
    if (r3 != null) results.add(r3);

    final Insight? r4 = _ruleWeekendVsWeekday(daysMap, currMonthKey);
    if (r4 != null) results.add(r4);

    final Insight? r5 = _ruleDailyAverageAndProjection(
      daysMap,
      monthsMap,
      today,
      currMonthKey,
    );
    if (r5 != null) results.add(r5);

    final Insight? r6 = _ruleClosedStreak(daysMap, today);
    if (r6 != null) results.add(r6);

    final Insight? r7 = _rulePositiveTrend(daysMap, currMonthKey, prevMonthKey);
    if (r7 != null) results.add(r7);

    results.sort(
      (Insight a, Insight b) =>
          a.severity.priority.compareTo(b.severity.priority),
    );

    if (results.length > maxInsights) {
      return results.sublist(0, maxInsights);
    }
    return results;
  }

  /// Rule 1: Category up or down versus last month in percent.
  static Insight? _ruleCategoryDelta(
    Map<String, DayRecord> daysMap,
    String currMonthKey,
    String prevMonthKey,
  ) {
    final Map<ExpenseCategory, double> currTotals = _categoryTotals(
      daysMap,
      currMonthKey,
    );
    final Map<ExpenseCategory, double> prevTotals = _categoryTotals(
      daysMap,
      prevMonthKey,
    );

    if (currTotals.isEmpty || prevTotals.isEmpty) return null;

    ExpenseCategory? bestCategory;
    double bestAbsDelta = 0.0;
    double bestPctDelta = 0.0;

    currTotals.forEach((ExpenseCategory category, double currAmount) {
      final double prevAmount = prevTotals[category] ?? 0.0;
      if (prevAmount <= 0) return;

      final double pct = ((currAmount - prevAmount) / prevAmount) * 100.0;
      if (pct.abs() >= 5.0 && pct.abs() > bestAbsDelta) {
        bestAbsDelta = pct.abs();
        bestPctDelta = pct;
        bestCategory = category;
      }
    });

    if (bestCategory == null) return null;

    final int roundedPct = bestAbsDelta.round();
    final bool isIncrease = bestPctDelta > 0;
    final String direction = isIncrease ? 'more' : 'less';

    return Insight(
      type: InsightType.categoryDelta,
      icon: isIncrease ? Icons.trending_up_rounded : Icons.trending_down_rounded,
      title: '${bestCategory!.label} ${isIncrease ? 'spike' : 'savings'}',
      message:
          'You spent $roundedPct% $direction on ${bestCategory!.label} than last month.',
      severity:
          isIncrease
              ? (roundedPct >= 25
                  ? InsightSeverity.warning
                  : InsightSeverity.info)
              : InsightSeverity.positive,
    );
  }

  /// Rule 2: Top category share of current month's spending.
  static Insight? _ruleTopCategoryShare(
    Map<String, DayRecord> daysMap,
    String currMonthKey,
  ) {
    final List<CategoryBreakdown> breakdown = AnalyticsService.categoryBreakdown(
      daysMap,
      monthKey: currMonthKey,
    );
    if (breakdown.isEmpty) return null;

    final int expenseCount = _monthExpenseCount(daysMap, currMonthKey);
    if (expenseCount < 2) return null;

    final CategoryBreakdown top = breakdown.first;
    final int sharePct = (top.percent * 100).round();
    if (sharePct <= 0) return null;

    return Insight(
      type: InsightType.topCategoryShare,
      icon: top.category.icon,
      title: 'Top category: ${top.category.label}',
      message:
          '${top.category.label} makes up $sharePct% of your spending this month (${Formatters.currency(top.amount)}).',
      severity:
          top.percent >= 0.50
              ? InsightSeverity.warning
              : InsightSeverity.info,
    );
  }

  /// Rule 3: Biggest spending day in the current month.
  static Insight? _ruleBiggestDay(
    Map<String, DayRecord> daysMap,
    String currMonthKey,
  ) {
    final List<DayRecord> activeDays = daysMap.entries
        .where(
          (MapEntry<String, DayRecord> e) =>
              e.key.startsWith(currMonthKey) && e.value.totalSpent > 0,
        )
        .map((MapEntry<String, DayRecord> e) => e.value)
        .toList();

    if (activeDays.length < 2) return null;

    activeDays.sort((DayRecord a, DayRecord b) => b.totalSpent.compareTo(a.totalSpent));
    final DayRecord biggest = activeDays.first;
    final DateTime? parsed = Formatters.parseDayKey(biggest.dateKey);
    final String dayLabel =
        parsed != null ? Formatters.dayMonthYear(parsed) : biggest.dateKey;
    final double monthTotal = AnalyticsService.monthSpent(daysMap, currMonthKey);
    final bool isHeavyDay = monthTotal > 0 && (biggest.totalSpent / monthTotal) >= 0.45;

    return Insight(
      type: InsightType.biggestDay,
      icon: Icons.local_fire_department_rounded,
      title: 'Biggest spending day',
      message:
          '$dayLabel was your highest spend day at ${Formatters.currency(biggest.totalSpent)}.',
      severity: isHeavyDay ? InsightSeverity.warning : InsightSeverity.info,
    );
  }

  /// Rule 4: Weekend versus weekday daily average comparison.
  static Insight? _ruleWeekendVsWeekday(
    Map<String, DayRecord> daysMap,
    String currMonthKey,
  ) {
    double weekendTotal = 0.0;
    int weekendDays = 0;
    double weekdayTotal = 0.0;
    int weekdayDays = 0;

    daysMap.forEach((String key, DayRecord record) {
      if (!key.startsWith(currMonthKey) || record.totalSpent <= 0) return;
      final DateTime? parsed = Formatters.parseDayKey(key);
      if (parsed == null) return;

      final bool isWeekend =
          parsed.weekday == DateTime.saturday ||
          parsed.weekday == DateTime.sunday;
      if (isWeekend) {
        weekendTotal += record.totalSpent;
        weekendDays++;
      } else {
        weekdayTotal += record.totalSpent;
        weekdayDays++;
      }
    });

    if (weekendDays == 0 || weekdayDays == 0) return null;

    final double weekendAvg = weekendTotal / weekendDays;
    final double weekdayAvg = weekdayTotal / weekdayDays;
    if (weekdayAvg <= 0) return null;

    final double pctDiff = ((weekendAvg - weekdayAvg) / weekdayAvg) * 100.0;
    if (pctDiff.abs() < 10.0) return null;

    final int roundedPct = pctDiff.abs().round();
    final bool weekendHigher = pctDiff > 0;

    return Insight(
      type: InsightType.weekendVsWeekday,
      icon: Icons.weekend_rounded,
      title: weekendHigher ? 'Weekend spend higher' : 'Calm weekends',
      message:
          'Weekend average (${Formatters.currency(weekendAvg)}) is $roundedPct% ${weekendHigher ? 'higher' : 'lower'} than weekdays (${Formatters.currency(weekdayAvg)}).',
      severity:
          weekendHigher
              ? (roundedPct >= 50
                  ? InsightSeverity.warning
                  : InsightSeverity.info)
              : InsightSeverity.positive,
    );
  }

  /// Rule 5: Daily average and, with a salary, projected run-out date.
  static Insight? _ruleDailyAverageAndProjection(
    Map<String, DayRecord> daysMap,
    Map<String, MonthIncome> monthsMap,
    DateTime today,
    String currMonthKey,
  ) {
    final double spent = AnalyticsService.monthSpent(daysMap, currMonthKey);
    if (spent <= 0) return null;

    final int elapsedDays = today.day.clamp(1, 31);
    final double dailyAvg = spent / elapsedDays;
    final double? salary = monthsMap[currMonthKey]?.salary;

    if (salary == null) {
      return Insight(
        type: InsightType.dailyAverageProjection,
        icon: Icons.speed_rounded,
        title: 'Daily pace',
        message:
            'You are averaging ${Formatters.currency(dailyAvg)}/day across $elapsedDays day(s) this month.',
        severity: InsightSeverity.info,
      );
    }

    final double balance = salary - spent;
    if (balance <= 0) {
      return Insight(
        type: InsightType.dailyAverageProjection,
        icon: Icons.warning_amber_rounded,
        title: 'Budget exhausted',
        message:
            'Your salary is exhausted this month at ${Formatters.currency(dailyAvg)}/day.',
        severity: InsightSeverity.critical,
      );
    }

    final int daysLeft = (balance / dailyAvg).floor();
    final DateTime runOutDate = today.add(Duration(days: daysLeft));
    final DateTime monthEnd = DateTime(today.year, today.month + 1, 0);

    if (!runOutDate.isAfter(monthEnd)) {
      return Insight(
        type: InsightType.dailyAverageProjection,
        icon: Icons.event_busy_rounded,
        title: 'Projected run-out',
        message:
            'At ${Formatters.currency(dailyAvg)}/day, your salary is projected to run out on ${Formatters.dayMonthYear(runOutDate)}.',
        severity:
            daysLeft <= 5 ? InsightSeverity.critical : InsightSeverity.warning,
      );
    }

    return Insight(
      type: InsightType.dailyAverageProjection,
      icon: Icons.verified_rounded,
      title: 'Healthy runway',
      message:
          'At ${Formatters.currency(dailyAvg)}/day, your salary comfortably covers the rest of the month.',
      severity: InsightSeverity.positive,
    );
  }

  /// Rule 6: Consecutive closed-days streak ending today or yesterday.
  static Insight? _ruleClosedStreak(
    Map<String, DayRecord> daysMap,
    DateTime today,
  ) {
    int streak = 0;
    DateTime cursor = today;

    // Allow streak to start from yesterday if today hasn't been closed yet.
    if (!(daysMap[Formatters.dayKey(cursor)]?.closed ?? false)) {
      cursor = today.subtract(const Duration(days: 1));
    }

    while (daysMap[Formatters.dayKey(cursor)]?.closed ?? false) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    if (streak < 2) return null;

    return Insight(
      type: InsightType.closedStreak,
      icon: Icons.lock_clock_rounded,
      title: '$streak-day close streak',
      message:
          'You closed $streak consecutive days in a row — steady daily tracking!',
      severity: InsightSeverity.positive,
    );
  }

  /// Rule 7: Positive insight when overall month spending is down vs last month.
  static Insight? _rulePositiveTrend(
    Map<String, DayRecord> daysMap,
    String currMonthKey,
    String prevMonthKey,
  ) {
    final double currTotal = AnalyticsService.monthSpent(daysMap, currMonthKey);
    final double prevTotal = AnalyticsService.monthSpent(daysMap, prevMonthKey);
    if (currTotal <= 0 || prevTotal <= 0 || currTotal >= prevTotal) {
      return null;
    }

    final int savedPct = (((prevTotal - currTotal) / prevTotal) * 100.0).round();
    if (savedPct < 5) return null;

    return Insight(
      type: InsightType.positiveTrend,
      icon: Icons.celebration_rounded,
      title: 'Spending is down $savedPct%',
      message:
          'Nice pace — you spent ${Formatters.currency(prevTotal - currTotal)} less than last month so far.',
      severity: InsightSeverity.positive,
    );
  }

  static Map<ExpenseCategory, double> _categoryTotals(
    Map<String, DayRecord> daysMap,
    String monthKey,
  ) {
    final Map<ExpenseCategory, double> totals = <ExpenseCategory, double>{};
    daysMap.forEach((String key, DayRecord record) {
      if (!key.startsWith(monthKey)) return;
      for (final Expense e in record.expenses) {
        totals[e.category] = (totals[e.category] ?? 0.0) + e.amount;
      }
    });
    return totals;
  }

  static int _monthExpenseCount(
    Map<String, DayRecord> daysMap,
    String monthKey,
  ) {
    int count = 0;
    daysMap.forEach((String key, DayRecord record) {
      if (key.startsWith(monthKey)) {
        count += record.expenses.length;
      }
    });
    return count;
  }
}
