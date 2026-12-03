import 'day_record.dart';

/// Aggregated monthly spending and salary summary for History and Analytics.
class MonthSummary {
  MonthSummary({
    required this.monthKey,
    required this.year,
    required this.month,
    required this.spent,
    required this.salary,
    required this.balance,
    required this.expenseCount,
    required this.closedDayCount,
    List<DayRecord> days = const <DayRecord>[],
  }) : days = List<DayRecord>.unmodifiable(days);

  final String monthKey;
  final int year;
  final int month;
  final double spent;
  final double? salary;
  final double balance;
  final int expenseCount;
  final int closedDayCount;
  final List<DayRecord> days;

  bool get hasSalary => salary != null;

  double get spentRatio {
    final double? sal = salary;
    if (sal == null) return 0.0;
    if (sal <= 0) return spent > 0 ? 1.0 : 0.0;
    return spent / sal;
  }
}
