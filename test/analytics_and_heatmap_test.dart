import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:spendwise/core/categories.dart';
import 'package:spendwise/models/day_record.dart';
import 'package:spendwise/models/expense.dart';
import 'package:spendwise/models/month_income.dart';
import 'package:spendwise/models/month_summary.dart';
import 'package:spendwise/models/payment_mode.dart';
import 'package:spendwise/services/analytics_service.dart';
import 'package:spendwise/widgets/heatmap_calendar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('en_IN');
  });

  Expense makeExpense(
    String id,
    ExpenseCategory category,
    double amount,
    DateTime time,
  ) {
    return Expense(
      id: id,
      category: category,
      amount: amount,
      mode: PaymentMode.upi,
      time: time,
    );
  }

  group('AnalyticsService unit tests', () {
    test('computes totals, category breakdown, and daily series accurately', () {
      final Map<String, DayRecord> days = <String, DayRecord>{
        '2026-12-01': DayRecord(
          dateKey: '2026-12-01',
          closed: true,
          expenses: <Expense>[
            makeExpense('1', ExpenseCategory.food, 600, DateTime(2026, 12, 1)),
            makeExpense('2', ExpenseCategory.travel, 400, DateTime(2026, 12, 1)),
          ],
        ),
        '2026-12-03': DayRecord(
          dateKey: '2026-12-03',
          closed: false,
          expenses: <Expense>[
            makeExpense('3', ExpenseCategory.food, 1000, DateTime(2026, 12, 3)),
          ],
        ),
        '2026-11-28': DayRecord(
          dateKey: '2026-11-28',
          closed: true,
          expenses: <Expense>[
            makeExpense('4', ExpenseCategory.rent, 5000, DateTime(2026, 11, 28)),
          ],
        ),
      };

      expect(AnalyticsService.totalSpent(days), 7000);
      expect(AnalyticsService.daySpent(days, '2026-12-01'), 1000);
      expect(AnalyticsService.monthSpent(days, '2026-12'), 2000);

      final List<CategoryBreakdown> decCats = AnalyticsService.categoryBreakdown(
        days,
        monthKey: '2026-12',
      );
      expect(decCats.length, 2);
      expect(decCats[0].category, ExpenseCategory.food);
      expect(decCats[0].amount, 1600);
      expect(decCats[0].percent, closeTo(0.8, 0.0001));
      expect(decCats[1].category, ExpenseCategory.travel);
      expect(decCats[1].percent, closeTo(0.2, 0.0001));

      final List<DailySpendPoint> series7 = AnalyticsService.dailySeries(
        days,
        days: 7,
        referenceDate: DateTime(2026, 12, 3),
      );
      expect(series7.length, 7);
      expect(series7.first.dateKey, '2026-11-27');
      expect(series7.last.dateKey, '2026-12-03');
      expect(series7.last.amount, 1000);

      final List<DailySpendPoint> series30 = AnalyticsService.dailySeries(
        days,
        days: 30,
        referenceDate: DateTime(2026, 12, 3),
      );
      expect(series30.length, 30);
    });

    test('buildMonthSummaries sorts newest first and handles missing salaries', () {
      final Map<String, DayRecord> days = <String, DayRecord>{
        '2025-12-15': DayRecord(
          dateKey: '2025-12-15',
          expenses: <Expense>[
            makeExpense('1', ExpenseCategory.bills, 1500, DateTime(2025, 12, 15)),
          ],
        ),
        '2026-12-02': DayRecord(
          dateKey: '2026-12-02',
          closed: true,
          expenses: <Expense>[
            makeExpense('2', ExpenseCategory.food, 500, DateTime(2026, 12, 2)),
          ],
        ),
      };
      final Map<String, MonthIncome> months = <String, MonthIncome>{
        '2026-12': MonthIncome(monthKey: '2026-12', salary: 50000),
      };

      final List<MonthSummary> summaries = AnalyticsService.buildMonthSummaries(
        days,
        months,
      );

      expect(summaries.length, 2);
      expect(summaries[0].monthKey, '2026-12');
      expect(summaries[0].hasSalary, isTrue);
      expect(summaries[0].balance, 49500);
      expect(summaries[0].closedDayCount, 1);

      expect(summaries[1].monthKey, '2025-12');
      expect(summaries[1].hasSalary, isFalse);
      expect(summaries[1].salary, isNull);
      expect(summaries[1].spent, 1500);

      expect(AnalyticsService.availableYears(summaries), <int>[2026, 2025]);
    });

    test('heatmapIntensityLevel maps 0..4 relative to max month spend', () {
      expect(AnalyticsService.heatmapIntensityLevel(0, 1000), 0);
      expect(AnalyticsService.heatmapIntensityLevel(100, 0), 0);
      expect(AnalyticsService.heatmapIntensityLevel(100, 1000), 1);
      expect(AnalyticsService.heatmapIntensityLevel(250, 1000), 1);
      expect(AnalyticsService.heatmapIntensityLevel(400, 1000), 2);
      expect(AnalyticsService.heatmapIntensityLevel(700, 1000), 3);
      expect(AnalyticsService.heatmapIntensityLevel(1000, 1000), 4);
    });
  });

  group('HeatmapCalendar widget tests', () {
    Color cellColor(WidgetTester tester, String dateKey) {
      final Container container = tester.widget<Container>(
        find.byKey(Key('heatmap_cell_$dateKey')),
      );
      final BoxDecoration decoration = container.decoration! as BoxDecoration;
      return decoration.color!;
    }

    testWidgets('renders 5 intensity levels, lock dot, and handles empty / 28-29-31 day months', (
      WidgetTester tester,
    ) async {
      final Map<String, DayRecord> days = <String, DayRecord>{
        // Peak = 1000 on 2026-12-05
        '2026-12-01': DayRecord(
          dateKey: '2026-12-01',
          expenses: <Expense>[
            makeExpense('a', ExpenseCategory.food, 200, DateTime(2026, 12, 1)),
          ],
        ), // 20% -> level 1
        '2026-12-02': DayRecord(
          dateKey: '2026-12-02',
          expenses: <Expense>[
            makeExpense('b', ExpenseCategory.food, 400, DateTime(2026, 12, 2)),
          ],
        ), // 40% -> level 2
        '2026-12-03': DayRecord(
          dateKey: '2026-12-03',
          closed: true,
          expenses: <Expense>[
            makeExpense('c', ExpenseCategory.food, 700, DateTime(2026, 12, 3)),
          ],
        ), // 70% -> level 3 + closed lock dot
        '2026-12-05': DayRecord(
          dateKey: '2026-12-05',
          expenses: <Expense>[
            makeExpense('d', ExpenseCategory.food, 1000, DateTime(2026, 12, 5)),
          ],
        ), // 100% -> level 4
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HeatmapCalendar(
                daysMap: days,
                initialMonth: DateTime(2026, 12, 1),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dec 2026 has 31 days
      expect(find.byKey(const Key('heatmap_cell_2026-12-31')), findsOneWidget);
      expect(cellColor(tester, '2026-12-04'), kHeatmapPalette[0]);
      expect(cellColor(tester, '2026-12-01'), kHeatmapPalette[1]);
      expect(cellColor(tester, '2026-12-02'), kHeatmapPalette[2]);
      expect(cellColor(tester, '2026-12-03'), kHeatmapPalette[3]);
      expect(cellColor(tester, '2026-12-05'), kHeatmapPalette[4]);

      // Lock dot present only on closed day
      expect(find.byKey(const Key('heatmap_lock_2026-12-03')), findsOneWidget);
      expect(find.byKey(const Key('heatmap_lock_2026-12-05')), findsNothing);

      // 28-day month (Feb 2026) with no data
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HeatmapCalendar(
                daysMap: const <String, DayRecord>{},
                initialMonth: DateTime(2026, 2, 1),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('heatmap_cell_2026-02-28')), findsOneWidget);
      expect(find.byKey(const Key('heatmap_cell_2026-02-29')), findsNothing);
      expect(cellColor(tester, '2026-02-14'), kHeatmapPalette[0]);

      // 29-day leap-year month (Feb 2024)
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HeatmapCalendar(
                daysMap: const <String, DayRecord>{},
                initialMonth: DateTime(2024, 2, 1),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('heatmap_cell_2024-02-29')), findsOneWidget);
    });
  });
}
