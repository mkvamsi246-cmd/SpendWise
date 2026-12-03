/// Monthly salary record keyed by `yyyy-MM` and added independently of daily expenses.
class MonthIncome {
  const MonthIncome({
    required this.monthKey,
    required this.salary,
    this.salaryDate,
  });

  final String monthKey;
  final double salary;
  final DateTime? salaryDate;

  MonthIncome copyWith({
    String? monthKey,
    double? salary,
    DateTime? salaryDate,
    bool clearSalaryDate = false,
  }) {
    return MonthIncome(
      monthKey: monthKey ?? this.monthKey,
      salary: salary ?? this.salary,
      salaryDate: clearSalaryDate ? null : (salaryDate ?? this.salaryDate),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'monthKey': monthKey,
        'salary': salary,
        'salaryDate': salaryDate?.toIso8601String(),
      };

  factory MonthIncome.fromJson(Map<String, dynamic> json) {
    final num rawSalary = (json['salary'] as num?) ?? 0;
    final String? rawDate = json['salaryDate'] as String?;
    return MonthIncome(
      monthKey: json['monthKey'] as String? ?? '',
      salary: rawSalary.toDouble(),
      salaryDate: rawDate != null ? DateTime.tryParse(rawDate) : null,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MonthIncome &&
        other.monthKey == monthKey &&
        other.salary == salary &&
        other.salaryDate == salaryDate;
  }

  @override
  int get hashCode => Object.hash(monthKey, salary, salaryDate);
}
