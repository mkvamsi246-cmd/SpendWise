import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:spendwise/core/categories.dart';
import 'package:spendwise/models/day_record.dart';
import 'package:spendwise/models/expense.dart';
import 'package:spendwise/models/insight.dart';
import 'package:spendwise/models/month_income.dart';
import 'package:spendwise/models/payment_mode.dart';
import 'package:spendwise/services/insights_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en_IN');
  });

  Expense exp(String id, ExpenseCategory cat, double amount, DateTime time) {
    return Expense(
      id: id,
      category: cat,
      amount: amount,
      mode: PaymentMode.upi,
      time: time,
    );
  }

  group('InsightsService rules', () {
    test('returns empty list when there is insufficient data', () {
      final List<Insight> insights = InsightsService.generate(
        const <String, DayRecord>{},
        const <String, MonthIncome>{},
        now: DateTime(2026, 12, 10),
      );
      expect(insights, isEmpty);
    });

    test('evaluates category delta, biggest day, top share, weekend vs weekday, projection, streak, and positive trend', () {
      // Reference date: Thursday, 10 Dec 2026.
      final DateTime now = DateTime(2026, 12, 10);

      final Map<String, DayRecord> days = <String, DayRecord>{
        // Previous month (Nov 2026): Food 1000, Shopping 9000 -> total 10,000
        '2026-11-10': DayRecord(
          dateKey: '2026-11-10',
          expenses: <Expense>[
            exp('p1', ExpenseCategory.food, 1000, DateTime(2026, 11, 10)),
            exp('p2', ExpenseCategory.shopping, 9000, DateTime(2026, 11, 10)),
          ],
        ),
        // Current month (Dec 2026):
        // Weekday (Tue 2026-12-08): Food 1,500 (+50% vs last month), closed
        '2026-12-08': DayRecord(
          dateKey: '2026-12-08',
          closed: true,
          expenses: <Expense>[
            exp('c1', ExpenseCategory.food, 1500, DateTime(2026, 12, 8)),
          ],
        ),
        // Weekday (Wed 2026-12-09): Travel 500, closed (2-day streak)
        '2026-12-09': DayRecord(
          dateKey: '2026-12-09',
          closed: true,
          expenses: <Expense>[
            exp('c2', ExpenseCategory.travel, 500, DateTime(2026, 12, 9)),
          ],
        ),
        // Weekend (Sat 2026-12-05): Food 3,000 -> weekend avg 3,000 vs weekday avg 1,000 (+200%)
        // Also biggest day (3,000) & Food total 4,500 / 5,000 = 90% share.
        // Also total 5,000 < Nov 10,000 (-50% positive trend).
        '2026-12-05': DayRecord(
          dateKey: '2026-12-05',
          closed: false,
          expenses: <Expense>[
            exp('c3', ExpenseCategory.food, 3000, DateTime(2026, 12, 5)),
          ],
        ),
        // Today (Thu 2026-12-10): closed -> 3-day streak (Dec 8, 9, 10)
        '2026-12-10': DayRecord(
          dateKey: '2026-12-10',
          closed: true,
          expenses: const <Expense>[],
        ),
      };

      // Salary = 6,000 -> spent 5,000 -> balance 1,000 -> dailyAvg 500/day -> runs out in 2 days (12 Dec)
      final Map<String, MonthIncome> months = <String, MonthIncome>{
        '2026-12': MonthIncome(monthKey: '2026-12', salary: 6000),
      };

      final List<Insight> insights = InsightsService.generate(
        days,
        months,
        now: now,
      );

      // Capped at 5 and sorted by severity priority (critical first)
      expect(insights.length, 5);
      for (int i = 0; i < insights.length - 1; i++) {
        expect(
          insights[i].severity.priority <= insights[i + 1].severity.priority,
          isTrue,
        );
      }

      // Critical projection rule should appear first
      expect(insights.first.type, InsightType.dailyAverageProjection);
      expect(insights.first.severity, InsightSeverity.critical);
      expect(insights.first.message, contains('12 Dec 2026'));
    });

    test('verifies individual rules: categoryDelta, topCategoryShare, biggestDay, weekendVsWeekday, closedStreak, positiveTrend, and no-salary pace', () {
      final DateTime now = DateTime(2026, 12, 10);

      // Case A: Category delta + positive trend + no salary daily pace
      final Map<String, DayRecord> caseA = <String, DayRecord>{
        '2026-11-05': DayRecord(
          dateKey: '2026-11-05',
          expenses: <Expense>[
            exp('1', ExpenseCategory.food, 1000, DateTime(2026, 11, 5)),
            exp('2', ExpenseCategory.bills, 3000, DateTime(2026, 11, 5)),
          ],
        ),
        '2026-12-03': DayRecord(
          dateKey: '2026-12-03',
          closed: true,
          expenses: <Expense>[
            exp('3', ExpenseCategory.food, 1320, DateTime(2026, 12, 3)),
          ],
        ),
        '2026-12-04': DayRecord(
          dateKey: '2026-12-04',
          closed: true,
          expenses: <Expense>[
            exp('4', ExpenseCategory.travel, 680, DateTime(2026, 12, 4)),
          ],
        ),
      };

      final List<Insight> insightsA = InsightsService.generate(
        caseA,
        const <String, MonthIncome>{},
        now: now,
      );

      final Insight delta = insightsA.firstWhere(
        (Insight i) => i.type == InsightType.categoryDelta,
      );
      expect(delta.message, contains('32% more on Food'));

      final Insight topShare = insightsA.firstWhere(
        (Insight i) => i.type == InsightType.topCategoryShare,
      );
      expect(topShare.message, contains('Food makes up 66%'));

      final Insight biggest = insightsA.firstWhere(
        (Insight i) => i.type == InsightType.biggestDay,
      );
      expect(biggest.message, contains('3 Dec 2026'));

      final Insight pace = insightsA.firstWhere(
        (Insight i) => i.type == InsightType.dailyAverageProjection,
      );
      expect(pace.message, contains('averaging ₹200/day'));

      final Insight positive = insightsA.firstWhere(
        (Insight i) => i.type == InsightType.positiveTrend,
      );
      expect(positive.title, contains('50%'));

      // Case B: Closed streak + weekend vs weekday
      final Map<String, DayRecord> caseB = <String, DayRecord>{
        '2026-12-05': DayRecord(
          // Saturday
          dateKey: '2026-12-05',
          expenses: <Expense>[
            exp('w1', ExpenseCategory.food, 2000, DateTime(2026, 12, 5)),
          ],
        ),
        '2026-12-08': DayRecord(
          // Tuesday
          dateKey: '2026-12-08',
          closed: true,
          expenses: <Expense>[
            exp('w2', ExpenseCategory.food, 1000, DateTime(2026, 12, 8)),
          ],
        ),
        '2026-12-09': DayRecord(
          dateKey: '2026-12-09',
          closed: true,
        ),
      };

      final List<Insight> insightsB = InsightsService.generate(
        caseB,
        const <String, MonthIncome>{},
        now: now,
      );

      final Insight weekend = insightsB.firstWhere(
        (Insight i) => i.type == InsightType.weekendVsWeekday,
      );
      expect(weekend.message, contains('100% higher'));

      final Insight streak = insightsB.firstWhere(
        (Insight i) => i.type == InsightType.closedStreak,
      );
      expect(streak.message, contains('2 consecutive days'));
    });
  });
}
