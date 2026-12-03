import 'package:flutter/foundation.dart';

import 'expense.dart';

/// All expenses for a single calendar day (`yyyy-MM-dd`) plus its lock state.
class DayRecord {
  DayRecord({
    required this.dateKey,
    this.closed = false,
    List<Expense> expenses = const <Expense>[],
  }) : expenses = List<Expense>.unmodifiable(expenses);

  final String dateKey;
  final bool closed;
  final List<Expense> expenses;

  double get totalSpent =>
      expenses.fold<double>(0.0, (double sum, Expense e) => sum + e.amount);

  DayRecord copyWith({
    String? dateKey,
    bool? closed,
    List<Expense>? expenses,
  }) {
    return DayRecord(
      dateKey: dateKey ?? this.dateKey,
      closed: closed ?? this.closed,
      expenses: expenses ?? this.expenses,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'dateKey': dateKey,
        'closed': closed,
        'expenses': expenses.map((Expense e) => e.toJson()).toList(),
      };

  factory DayRecord.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawExpenses =
        json['expenses'] is List<dynamic>
            ? json['expenses'] as List<dynamic>
            : <dynamic>[];

    final List<Expense> parsedExpenses = <Expense>[];
    for (final dynamic item in rawExpenses) {
      if (item is Map<String, dynamic>) {
        parsedExpenses.add(Expense.fromJson(item));
      } else if (item is Map) {
        parsedExpenses.add(Expense.fromJson(Map<String, dynamic>.from(item)));
      }
    }

    return DayRecord(
      dateKey: json['dateKey'] as String? ?? '',
      closed: json['closed'] as bool? ?? false,
      expenses: parsedExpenses,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DayRecord &&
        other.dateKey == dateKey &&
        other.closed == closed &&
        listEquals(other.expenses, expenses);
  }

  @override
  int get hashCode => Object.hash(dateKey, closed, Object.hashAll(expenses));
}
