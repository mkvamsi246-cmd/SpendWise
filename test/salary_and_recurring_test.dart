import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendwise/core/categories.dart';
import 'package:spendwise/models/month_income.dart';
import 'package:spendwise/models/payment_mode.dart';
import 'package:spendwise/models/recurring_template.dart';
import 'package:spendwise/providers/expense_provider.dart';
import 'package:spendwise/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ExpenseProvider> createLoggedInProvider() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final StorageService storage = StorageService(prefs);
    final ExpenseProvider provider = ExpenseProvider(storage);
    await provider.init();
    await provider.loginAs('Priya');
    return provider;
  }

  group('Salary and balance logic', () {
    test('works with no salary', () async {
      final ExpenseProvider provider = await createLoggedInProvider();

      provider.addExpense(
        category: ExpenseCategory.food,
        amount: 350,
        mode: PaymentMode.upi,
        dateKey: '2026-12-01',
        time: DateTime(2026, 12, 1, 12, 0),
      );

      expect(provider.monthSalary('2026-12'), isNull);
      expect(provider.monthSpent('2026-12'), 350);
      expect(provider.monthBalance('2026-12'), -350);
      expect(provider.spentPercent('2026-12'), 0.0);
      expect(provider.isMonthExhausted('2026-12'), isFalse);
    });

    test('salary added after earlier expenses deducts all expenses of that month', () async {
      final ExpenseProvider provider = await createLoggedInProvider();

      provider.addExpense(
        category: ExpenseCategory.groceries,
        amount: 1200,
        mode: PaymentMode.upi,
        dateKey: '2026-12-01',
        time: DateTime(2026, 12, 1, 9, 30),
      );
      provider.addExpense(
        category: ExpenseCategory.travel,
        amount: 800,
        mode: PaymentMode.cash,
        dateKey: '2026-12-03',
        time: DateTime(2026, 12, 3, 18, 0),
      );

      provider.setSalary(
        monthKey: '2026-12',
        salary: 50000,
        salaryDate: DateTime(2026, 12, 5),
      );

      expect(provider.monthSalary('2026-12'), 50000);
      expect(provider.monthSpent('2026-12'), 2000);
      expect(provider.monthBalance('2026-12'), 48000);
      expect(provider.spentPercent('2026-12'), closeTo(0.04, 0.0001));
      expect(provider.isMonthExhausted('2026-12'), isFalse);
    });

    test('salary edited and removed/restored updates balance and percent accurately', () async {
      final ExpenseProvider provider = await createLoggedInProvider();

      provider.addExpense(
        category: ExpenseCategory.rent,
        amount: 16000,
        mode: PaymentMode.upi,
        dateKey: '2026-12-02',
        time: DateTime(2026, 12, 2, 10, 0),
      );
      provider.setSalary(
        monthKey: '2026-12',
        salary: 20000,
        salaryDate: DateTime(2026, 12, 1),
      );
      final MonthIncome original = provider.monthIncome('2026-12')!;

      expect(provider.spentPercent('2026-12'), closeTo(0.80, 0.0001));
      expect(provider.monthBalance('2026-12'), 4000);

      // Edit salary downward so > 90% spent.
      provider.setSalary(
        monthKey: '2026-12',
        salary: 17000,
        salaryDate: DateTime(2026, 12, 1),
      );
      expect(provider.monthBalance('2026-12'), 1000);
      expect(provider.spentPercent('2026-12'), greaterThan(0.90));
      expect(provider.isMonthExhausted('2026-12'), isFalse);

      // Remove and undo restore.
      expect(provider.removeSalary('2026-12'), isTrue);
      expect(provider.monthSalary('2026-12'), isNull);
      expect(provider.isMonthExhausted('2026-12'), isFalse);

      provider.restoreSalary(original, '2026-12');
      expect(provider.monthSalary('2026-12'), 20000);
      expect(provider.monthBalance('2026-12'), 4000);
    });

    test('balance exactly zero marks month as exhausted', () async {
      final ExpenseProvider provider = await createLoggedInProvider();

      provider.addExpense(
        category: ExpenseCategory.shopping,
        amount: 25000,
        mode: PaymentMode.card,
        dateKey: '2026-12-04',
        time: DateTime(2026, 12, 4, 15, 0),
      );
      provider.setSalary(
        monthKey: '2026-12',
        salary: 25000,
        salaryDate: DateTime(2026, 12, 1),
      );

      expect(provider.monthBalance('2026-12'), 0);
      expect(provider.spentPercent('2026-12'), 1.0);
      expect(provider.isMonthExhausted('2026-12'), isTrue);
    });
  });

  group('Recurring template monthly tracking & restore', () {
    test('tracks monthly usage and restores deleted template at exact position', () async {
      final ExpenseProvider provider = await createLoggedInProvider();

      final RecurringTemplate t1 = provider.addRecurring(
        title: 'Rent',
        category: ExpenseCategory.rent,
        amount: 14000,
        mode: PaymentMode.upi,
      )!;
      final RecurringTemplate t2 = provider.addRecurring(
        title: 'Netflix',
        category: ExpenseCategory.entertainment,
        amount: 649,
        mode: PaymentMode.card,
      )!;

      expect(provider.isTemplateAddedInMonth(t2.id, '2026-12'), isFalse);
      final expense = provider.addExpense(
        category: t2.category,
        amount: t2.amount,
        mode: t2.mode,
        dateKey: '2026-12-03',
        templateId: t2.id,
      )!;
      expect(provider.isTemplateAddedInMonth(t2.id, '2026-12'), isTrue);

      // Undoing the quick-added expense clears the monthly badge.
      provider.deleteExpense('2026-12-03', expense.id);
      expect(provider.isTemplateAddedInMonth(t2.id, '2026-12'), isFalse);

      // Delete first template and restore at index 0.
      final int idx = provider.indexOfRecurring(t1.id);
      expect(idx, 0);
      expect(provider.deleteRecurring(t1.id), isTrue);
      expect(provider.recurringTemplates, <RecurringTemplate>[t2]);

      expect(provider.restoreRecurring(t1, index: idx), isTrue);
      expect(provider.recurringTemplates, <RecurringTemplate>[t1, t2]);
    });
  });
}
