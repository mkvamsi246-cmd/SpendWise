import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendwise/core/categories.dart';
import 'package:spendwise/core/formatters.dart';
import 'package:spendwise/models/day_record.dart';
import 'package:spendwise/models/expense.dart';
import 'package:spendwise/models/month_income.dart';
import 'package:spendwise/models/month_summary.dart';
import 'package:spendwise/models/payment_mode.dart';
import 'package:spendwise/models/user_expense_data.dart';
import 'package:spendwise/providers/expense_provider.dart';
import 'package:spendwise/screens/history_tab.dart';
import 'package:spendwise/screens/home_tab.dart';
import 'package:spendwise/screens/storage_recovery_screen.dart';
import 'package:spendwise/screens/wrap_up_screen.dart';
import 'package:spendwise/services/analytics_service.dart';
import 'package:spendwise/services/insights_service.dart';
import 'package:spendwise/services/pdf_export_service.dart';
import 'package:spendwise/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('en_IN');
  });

  Future<ExpenseProvider> createProvider({
    Map<String, Object> initialPrefs = const <String, Object>{},
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final StorageService storage = StorageService(prefs);
    final ExpenseProvider provider = ExpenseProvider(storage);
    await provider.init();
    addTearDown(provider.dispose);
    return provider;
  }

  group('Module 4 edge-case unit tests', () {
    test('leap-year February (2024-02-29) is handled across Analytics and Wrap-up helpers', () async {
      final ExpenseProvider provider = await createProvider();
      await provider.loginAs('LeapUser');

      provider.setSalary(
        monthKey: '2024-02',
        salary: 10000,
        salaryDate: DateTime(2024, 2, 1),
      );
      provider.addExpense(
        category: ExpenseCategory.food,
        amount: 2900,
        mode: PaymentMode.upi,
        dateKey: '2024-02-29',
        time: DateTime(2024, 2, 29, 20, 0),
      );

      final List<MonthSummary> summaries = AnalyticsService.buildMonthSummaries(
        provider.daysMap,
        provider.monthsMap,
      );
      expect(summaries.single.monthKey, '2024-02');
      expect(summaries.single.spent, 2900);
      expect(summaries.single.balance, 7100);
      expect(
        AnalyticsService.daysSalaryLasted(
          provider.daysMap,
          provider.monthsMap,
          '2024-02',
          referenceDate: DateTime(2024, 2, 29),
        ),
        29,
      );
    });

    test('month change at midnight separates 23:59:59 and 00:00:00 cleanly', () async {
      final ExpenseProvider provider = await createProvider();
      await provider.loginAs('Midnight');

      final DateTime beforeMidnight = DateTime(2026, 11, 30, 23, 59, 59);
      final DateTime atMidnight = DateTime(2026, 12, 1, 0, 0, 0);

      provider.addExpense(
        category: ExpenseCategory.food,
        amount: 400,
        mode: PaymentMode.cash,
        time: beforeMidnight,
      );
      provider.addExpense(
        category: ExpenseCategory.travel,
        amount: 700,
        mode: PaymentMode.upi,
        time: atMidnight,
      );

      expect(provider.daySpent('2026-11-30'), 400);
      expect(provider.daySpent('2026-12-01'), 700);
      expect(provider.monthSpent('2026-11'), 400);
      expect(provider.monthSpent('2026-12'), 700);
    });

    test('same name in different capitals resolves to one profile and one storage key', () async {
      final ExpenseProvider provider = await createProvider();
      await provider.loginAs('Vamsi');
      provider.addExpense(
        category: ExpenseCategory.bills,
        amount: 1200,
        mode: PaymentMode.upi,
        dateKey: '2026-12-01',
      );
      await provider.flush();

      await provider.loginAs('  VAMSI ');
      expect(provider.profiles.length, 1);
      expect(provider.daySpent('2026-12-01'), 1200);

      await provider.loginAs('vamsi');
      expect(provider.profiles.length, 1);
      expect(provider.totalSpent, 1200);
    });

    test('very large amounts format in Indian grouping without precision loss', () {
      expect(Formatters.currency(9999999), '₹99,99,999');
      expect(Formatters.currency(99999999), '₹9,99,99,999');
      expect(Formatters.currency(-1234567), '-₹12,34,567');
    });

    test('5,000+ records compute analytics, insights, JSON round-trip, and PDF bytes accurately', () async {
      final Map<String, DayRecord> days = <String, DayRecord>{};
      final DateTime start = DateTime(2025, 12, 1);
      int idCounter = 0;

      // 360 days * 14 expenses = 5,040 records
      for (int d = 0; d < 360; d++) {
        final DateTime day = start.add(Duration(days: d));
        final String key = Formatters.dayKey(day);
        final List<Expense> list = List<Expense>.generate(14, (int i) {
          idCounter++;
          return Expense(
            id: 'e-$idCounter',
            category: ExpenseCategory.values[i % ExpenseCategory.values.length],
            amount: 100.0 + i,
            mode: PaymentMode.values[i % PaymentMode.values.length],
            time: day.add(Duration(minutes: i * 10)),
          );
        });
        days[key] = DayRecord(dateKey: key, closed: d % 2 == 0, expenses: list);
      }

      final Map<String, MonthIncome> months = <String, MonthIncome>{
        '2026-11': MonthIncome(monthKey: '2026-11', salary: 100000),
      };

      expect(idCounter, 5040);

      // Total per day = sum(100..113) = 1491; 360 * 1491 = 536,760
      expect(AnalyticsService.totalSpent(days), 536760);
      expect(AnalyticsService.categoryBreakdown(days).isNotEmpty, isTrue);
      expect(
        AnalyticsService.buildMonthSummaries(days, months).length,
        greaterThanOrEqualTo(12),
      );
      expect(
        InsightsService.generate(days, months, now: DateTime(2026, 11, 25)),
        isNotEmpty,
      );

      final UserExpenseData snapshot = UserExpenseData(
        days: days,
        months: months,
      );
      final UserExpenseData roundTrip = UserExpenseData.fromJson(
        snapshot.toJson(),
      );
      expect(roundTrip.days.length, 360);

      // Build PDF bytes for one month from the large dataset using Helvetica in unit test
      final Uint8List pdfBytes = await PdfExportService.buildPdf(
        userName: 'ScaleTest',
        fromMonthKey: '2026-11',
        toMonthKey: '2026-11',
        daysMap: days,
        monthsMap: months,
        regularFont: pw.Font.helvetica(),
        boldFont: pw.Font.helveticaBold(),
      );
      expect(pdfBytes.length, greaterThan(500));
      expect(utf8.decode(pdfBytes.sublist(0, 5)), '%PDF-');
    });

    test('wrap-up auto-trigger flag fires once per month and storage recovery clears damaged keys', () async {
      final ExpenseProvider provider = await createProvider(
        initialPrefs: <String, Object>{
          'expense_profiles': 'bad-json{{{',
          'expense_last_user': 'Aarav',
        },
      );

      expect(provider.hasCorruptedStorage, isTrue);
      expect(provider.corruptedStorageKeys, contains('expense_profiles'));

      await provider.recoverCorruptedStorage();
      expect(provider.hasCorruptedStorage, isFalse);

      await provider.loginAs('Aarav');
      provider.setSalary(monthKey: '2026-12', salary: 1000);
      provider.addExpense(
        category: ExpenseCategory.rent,
        amount: 1000,
        mode: PaymentMode.upi,
        dateKey: '2026-12-03',
      );

      expect(provider.isMonthExhausted('2026-12'), isTrue);
      expect(provider.hasAutoWrappedMonth('2026-12'), isFalse);
      provider.markMonthWrappedUp('2026-12');
      expect(provider.hasAutoWrappedMonth('2026-12'), isTrue);
    });
  });

  group('Module 4 widget tests', () {
    testWidgets('zero data renders HomeTab, HistoryTab, and WrapUpScreen cleanly', (
      WidgetTester tester,
    ) async {
      final ExpenseProvider provider = await createProvider();
      await provider.loginAs('ZeroData');

      await tester.pumpWidget(
        ChangeNotifierProvider<ExpenseProvider>.value(
          value: provider,
          child: MaterialApp(
            home: Scaffold(
              body: HomeTab(
                onOpenAdd: () {},
                onFirstSalaryAdded: () {},
                onWrapUpMonth: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your spending insights live here'), findsOneWidget);

      await tester.pumpWidget(
        ChangeNotifierProvider<ExpenseProvider>.value(
          value: provider,
          child: MaterialApp(
            home: Scaffold(body: HistoryTab(onOpenAdd: () {})),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No spending history yet'), findsOneWidget);

      await tester.pumpWidget(
        ChangeNotifierProvider<ExpenseProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: WrapUpScreen(monthKey: '2026-12'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Salary vs Spent'), findsOneWidget);
    });

    testWidgets('very large amounts render on HomeTab without overflow errors', (
      WidgetTester tester,
    ) async {
      final ExpenseProvider provider = await createProvider();
      await provider.loginAs('BigSpend');
      final String monthKey = Formatters.monthKey(DateTime.now());
      provider.setSalary(monthKey: monthKey, salary: 9999999);
      provider.addExpense(
        category: ExpenseCategory.shopping,
        amount: 9999999,
        mode: PaymentMode.card,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<ExpenseProvider>.value(
          value: provider,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 360,
                child: HomeTab(
                  onOpenAdd: () {},
                  onFirstSalaryAdded: () {},
                  onWrapUpMonth: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await provider.flush();
    });

    testWidgets('StorageRecoveryScreen clears damaged data and navigates cleanly', (
      WidgetTester tester,
    ) async {
      final ExpenseProvider provider = await createProvider(
        initialPrefs: <String, Object>{'expense_profiles': 'broken['},
      );
      expect(provider.hasCorruptedStorage, isTrue);

      await tester.pumpWidget(
        ChangeNotifierProvider<ExpenseProvider>.value(
          value: provider,
          child: MaterialApp(
            routes: <String, WidgetBuilder>{
              '/welcome': (_) => const Scaffold(body: Text('Welcome Ready')),
            },
            home: const StorageRecoveryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Storage recovery needed'), findsOneWidget);

      await tester.tap(find.text('Clear damaged entries & continue'));
      await tester.pumpAndSettle();
      expect(provider.hasCorruptedStorage, isFalse);
      expect(find.text('Welcome Ready'), findsOneWidget);
      await provider.flush();
    });
  });
}
