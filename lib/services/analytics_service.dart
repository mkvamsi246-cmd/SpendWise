import '../core/categories.dart';
import '../core/formatters.dart';
import '../models/day_record.dart';
import '../models/expense.dart';
import '../models/month_income.dart';
import '../models/month_summary.dart';

/// Per-category spend aggregation with percentage share (0.0 to 1.0).
class CategoryBreakdown {
  const CategoryBreakdown({
    required this.category,
    required this.amount,
    required this.percent,
  });

  final ExpenseCategory category;
  final double amount;
  final double percent;
}

/// Single day point used in the Home daily spend bar chart.
class DailySpendPoint {
  const DailySpendPoint({
    required this.dateKey,
    required this.date,
    required this.amount,
    required this.closed,
  });

  final String dateKey;
  final DateTime date;
  final double amount;
  final bool closed;
}

/// Weekday spend total used in the month-end wrap-up story.
class WeekdaySpend {
  const WeekdaySpend({
    required this.weekdayName,
    required this.amount,
    required this.expenseCount,
  });

  final String weekdayName;
  final double amount;
  final int expenseCount;
}

/// Pure Dart calculations for totals, breakdowns, heatmap levels, wrap-up, and history summaries.
abstract final class AnalyticsService {
  /// Cumulative spend across all recorded days.
  static double totalSpent(Map<String, DayRecord> daysMap) {
    double sum = 0.0;
    for (final DayRecord record in daysMap.values) {
      sum += record.totalSpent;
    }
    return sum;
  }

  /// Spend for a single `yyyy-MM-dd` key.
  static double daySpent(Map<String, DayRecord> daysMap, String dateKey) {
    return daysMap[dateKey]?.totalSpent ?? 0.0;
  }

  /// Spend across all days within [monthKey] (`yyyy-MM`).
  static double monthSpent(Map<String, DayRecord> daysMap, String monthKey) {
    double sum = 0.0;
    daysMap.forEach((String key, DayRecord record) {
      if (key.startsWith(monthKey)) {
        sum += record.totalSpent;
      }
    });
    return sum;
  }

  /// Category totals sorted descending; scoped to [monthKey] when provided.
  static List<CategoryBreakdown> categoryBreakdown(
    Map<String, DayRecord> daysMap, {
    String? monthKey,
  }) {
    final Map<ExpenseCategory, double> totals = <ExpenseCategory, double>{};
    double grandTotal = 0.0;

    daysMap.forEach((String key, DayRecord record) {
      if (monthKey != null && !key.startsWith(monthKey)) return;
      for (final Expense expense in record.expenses) {
        totals[expense.category] =
            (totals[expense.category] ?? 0.0) + expense.amount;
        grandTotal += expense.amount;
      }
    });

    if (totals.isEmpty || grandTotal <= 0) {
      return const <CategoryBreakdown>[];
    }

    final List<CategoryBreakdown> list = totals.entries
        .map(
          (MapEntry<ExpenseCategory, double> entry) => CategoryBreakdown(
            category: entry.key,
            amount: entry.value,
            percent: entry.value / grandTotal,
          ),
        )
        .toList()
      ..sort((CategoryBreakdown a, CategoryBreakdown b) {
        return b.amount.compareTo(a.amount);
      });

    return list;
  }

  /// Daily spend series of length [days] ending on [referenceDate] (oldest to newest).
  static List<DailySpendPoint> dailySeries(
    Map<String, DayRecord> daysMap, {
    required int days,
    DateTime? referenceDate,
  }) {
    if (days <= 0) return const <DailySpendPoint>[];

    final DateTime now = referenceDate ?? DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);

    return List<DailySpendPoint>.generate(days, (int index) {
      final DateTime date = today.subtract(Duration(days: days - 1 - index));
      final String key = Formatters.dayKey(date);
      final DayRecord? record = daysMap[key];
      return DailySpendPoint(
        dateKey: key,
        date: date,
        amount: record?.totalSpent ?? 0.0,
        closed: record?.closed ?? false,
      );
    });
  }

  /// Highest single-day total within [monthKey] (`yyyy-MM`).
  static double maxDaySpentInMonth(
    Map<String, DayRecord> daysMap,
    String monthKey,
  ) {
    double maxAmount = 0.0;
    daysMap.forEach((String key, DayRecord record) {
      if (key.startsWith(monthKey) && record.totalSpent > maxAmount) {
        maxAmount = record.totalSpent;
      }
    });
    return maxAmount;
  }

  /// Highest spending [DayRecord] within [monthKey], or `null` if no spend.
  static DayRecord? biggestDayInMonth(
    Map<String, DayRecord> daysMap,
    String monthKey,
  ) {
    DayRecord? biggest;
    daysMap.forEach((String key, DayRecord record) {
      if (!key.startsWith(monthKey) || record.totalSpent <= 0) return;
      if (biggest == null || record.totalSpent > biggest!.totalSpent) {
        biggest = record;
      }
    });
    return biggest;
  }

  /// Weekday with the highest cumulative spend in [monthKey], or `null` if none.
  static WeekdaySpend? busiestWeekdayInMonth(
    Map<String, DayRecord> daysMap,
    String monthKey,
  ) {
    final Map<int, ({double amount, int count})> byWeekday =
        <int, ({double amount, int count})>{};

    daysMap.forEach((String key, DayRecord record) {
      if (!key.startsWith(monthKey) || record.expenses.isEmpty) return;
      final DateTime? parsed = Formatters.parseDayKey(key);
      if (parsed == null) return;
      final prev = byWeekday[parsed.weekday] ?? (amount: 0.0, count: 0);
      byWeekday[parsed.weekday] = (
        amount: prev.amount + record.totalSpent,
        count: prev.count + record.expenses.length,
      );
    });

    if (byWeekday.isEmpty) return null;

    int bestWeekday = byWeekday.keys.first;
    ({double amount, int count}) bestStats = byWeekday[bestWeekday]!;
    byWeekday.forEach((int weekday, ({double amount, int count}) stats) {
      if (stats.amount > bestStats.amount) {
        bestWeekday = weekday;
        bestStats = stats;
      }
    });

    // Reference week starting Monday 2026-11-30 (weekday 1).
    final DateTime sampleDate = DateTime(2026, 11, 29 + bestWeekday);
    return WeekdaySpend(
      weekdayName: Formatters.dayName(sampleDate),
      amount: bestStats.amount,
      expenseCount: bestStats.count,
    );
  }

  /// Computes how many days in [monthKey] the salary lasted before cumulative spend reached salary.
  ///
  /// Returns `null` when no salary is configured.
  static int? daysSalaryLasted(
    Map<String, DayRecord> daysMap,
    Map<String, MonthIncome> monthsMap,
    String monthKey, {
    DateTime? referenceDate,
  }) {
    final double? salary = monthsMap[monthKey]?.salary;
    if (salary == null) return null;

    final DateTime? monthStart = Formatters.parseMonthKey(monthKey);
    if (monthStart == null) return null;

    final DateTime now = referenceDate ?? DateTime.now();
    final int daysInMonth =
        DateTime(monthStart.year, monthStart.month + 1, 0).day;
    final bool isCurrentMonth =
        now.year == monthStart.year && now.month == monthStart.month;
    final int elapsedDays = isCurrentMonth ? now.day : daysInMonth;

    final List<String> sortedKeys = daysMap.keys
        .where((String k) => k.startsWith(monthKey))
        .toList()
      ..sort();

    double running = 0.0;
    for (final String key in sortedKeys) {
      running += daysMap[key]!.totalSpent;
      if (running >= salary) {
        final DateTime? parsed = Formatters.parseDayKey(key);
        if (parsed != null) {
          return parsed.day;
        }
      }
    }

    return elapsedDays;
  }

  /// Maps a day's [amount] to 5 intensity levels (`0..4`) relative to [maxMonthAmount].
  static int heatmapIntensityLevel(double amount, double maxMonthAmount) {
    if (amount <= 0 || maxMonthAmount <= 0) {
      return 0;
    }
    final double ratio = (amount / maxMonthAmount).clamp(0.0, 1.0);
    if (ratio <= 0.25) return 1;
    if (ratio <= 0.50) return 2;
    if (ratio <= 0.75) return 3;
    return 4;
  }

  /// Builds newest-first [MonthSummary] items across all recorded days and salaries.
  static List<MonthSummary> buildMonthSummaries(
    Map<String, DayRecord> daysMap,
    Map<String, MonthIncome> monthsMap,
  ) {
    final Set<String> monthKeys = <String>{...monthsMap.keys};
    for (final String dayKey in daysMap.keys) {
      if (dayKey.length >= 7) {
        monthKeys.add(dayKey.substring(0, 7));
      }
    }

    final List<String> sortedKeys = monthKeys.toList()
      ..sort((String a, String b) => b.compareTo(a));

    final List<MonthSummary> summaries = <MonthSummary>[];
    for (final String key in sortedKeys) {
      final DateTime? parsed = Formatters.parseMonthKey(key);
      if (parsed == null) continue;

      final List<DayRecord> monthDays = daysMap.entries
          .where((MapEntry<String, DayRecord> e) => e.key.startsWith(key))
          .map((MapEntry<String, DayRecord> e) => e.value)
          .toList()
        ..sort((DayRecord a, DayRecord b) => b.dateKey.compareTo(a.dateKey));

      double spent = 0.0;
      int expenseCount = 0;
      int closedCount = 0;
      for (final DayRecord day in monthDays) {
        spent += day.totalSpent;
        expenseCount += day.expenses.length;
        if (day.closed) closedCount++;
      }

      final double? salary = monthsMap[key]?.salary;
      final double balance = (salary ?? 0.0) - spent;

      summaries.add(
        MonthSummary(
          monthKey: key,
          year: parsed.year,
          month: parsed.month,
          spent: spent,
          salary: salary,
          balance: balance,
          expenseCount: expenseCount,
          closedDayCount: closedCount,
          days: monthDays,
        ),
      );
    }

    return summaries;
  }

  /// Distinct years present in [summaries], sorted descending.
  static List<int> availableYears(List<MonthSummary> summaries) {
    final Set<int> years = summaries.map((MonthSummary s) => s.year).toSet();
    final List<int> sorted = years.toList()..sort((int a, int b) => b.compareTo(a));
    return sorted;
  }
}
