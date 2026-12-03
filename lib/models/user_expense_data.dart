import 'package:flutter/foundation.dart';

import 'day_record.dart';
import 'month_income.dart';
import 'recurring_template.dart';

/// Complete serialized snapshot for a single user profile.
class UserExpenseData {
  UserExpenseData({
    Map<String, DayRecord> days = const <String, DayRecord>{},
    Map<String, MonthIncome> months = const <String, MonthIncome>{},
    List<RecurringTemplate> recurring = const <RecurringTemplate>[],
    Set<String> wrappedUpMonths = const <String>{},
  }) : days = Map<String, DayRecord>.unmodifiable(days),
       months = Map<String, MonthIncome>.unmodifiable(months),
       recurring = List<RecurringTemplate>.unmodifiable(recurring),
       wrappedUpMonths = Set<String>.unmodifiable(wrappedUpMonths);

  factory UserExpenseData.empty() => UserExpenseData();

  final Map<String, DayRecord> days;
  final Map<String, MonthIncome> months;
  final List<RecurringTemplate> recurring;

  /// Month keys (`yyyy-MM`) for which the exhausted wrap-up has already auto-opened.
  final Set<String> wrappedUpMonths;

  UserExpenseData copyWith({
    Map<String, DayRecord>? days,
    Map<String, MonthIncome>? months,
    List<RecurringTemplate>? recurring,
    Set<String>? wrappedUpMonths,
  }) {
    return UserExpenseData(
      days: days ?? this.days,
      months: months ?? this.months,
      recurring: recurring ?? this.recurring,
      wrappedUpMonths: wrappedUpMonths ?? this.wrappedUpMonths,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'days': days.map(
          (String key, DayRecord value) =>
              MapEntry<String, dynamic>(key, value.toJson()),
        ),
        'months': months.map(
          (String key, MonthIncome value) =>
              MapEntry<String, dynamic>(key, value.toJson()),
        ),
        'recurring': recurring.map((RecurringTemplate r) => r.toJson()).toList(),
        'wrappedUpMonths': wrappedUpMonths.toList(),
      };

  factory UserExpenseData.fromJson(Map<String, dynamic> json) {
    final Map<String, DayRecord> parsedDays = <String, DayRecord>{};
    final dynamic rawDays = json['days'];
    if (rawDays is Map) {
      rawDays.forEach((dynamic key, dynamic value) {
        if (key is String && value is Map) {
          final DayRecord record = DayRecord.fromJson(
            Map<String, dynamic>.from(value),
          );
          final String resolvedKey =
              record.dateKey.isNotEmpty ? record.dateKey : key;
          parsedDays[key] = record.copyWith(dateKey: resolvedKey);
        }
      });
    }

    final Map<String, MonthIncome> parsedMonths = <String, MonthIncome>{};
    final dynamic rawMonths = json['months'];
    if (rawMonths is Map) {
      rawMonths.forEach((dynamic key, dynamic value) {
        if (key is String && value is Map) {
          final MonthIncome income = MonthIncome.fromJson(
            Map<String, dynamic>.from(value),
          );
          final String resolvedKey =
              income.monthKey.isNotEmpty ? income.monthKey : key;
          parsedMonths[key] = income.copyWith(monthKey: resolvedKey);
        }
      });
    }

    final List<RecurringTemplate> parsedRecurring = <RecurringTemplate>[];
    final dynamic rawRecurring = json['recurring'];
    if (rawRecurring is List) {
      for (final dynamic item in rawRecurring) {
        if (item is Map) {
          parsedRecurring.add(
            RecurringTemplate.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final Set<String> parsedWrapped = <String>{};
    final dynamic rawWrapped = json['wrappedUpMonths'];
    if (rawWrapped is List) {
      for (final dynamic item in rawWrapped) {
        if (item is String && item.isNotEmpty) {
          parsedWrapped.add(item);
        }
      }
    }

    return UserExpenseData(
      days: parsedDays,
      months: parsedMonths,
      recurring: parsedRecurring,
      wrappedUpMonths: parsedWrapped,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserExpenseData &&
        mapEquals(other.days, days) &&
        mapEquals(other.months, months) &&
        listEquals(other.recurring, recurring) &&
        setEquals(other.wrappedUpMonths, wrappedUpMonths);
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(days.entries),
        Object.hashAll(months.entries),
        Object.hashAll(recurring),
        Object.hashAll(wrappedUpMonths),
      );
}
