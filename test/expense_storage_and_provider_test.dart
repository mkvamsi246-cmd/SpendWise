import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendwise/core/categories.dart';
import 'package:spendwise/models/day_record.dart';
import 'package:spendwise/models/expense.dart';
import 'package:spendwise/models/month_income.dart';
import 'package:spendwise/models/payment_mode.dart';
import 'package:spendwise/models/recurring_template.dart';
import 'package:spendwise/models/user_expense_data.dart';
import 'package:spendwise/models/user_profile.dart';
import 'package:spendwise/providers/expense_provider.dart';
import 'package:spendwise/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Model JSON round trips', () {
    test('UserProfile toJson/fromJson/copyWith preserves data', () {
      final DateTime created = DateTime(2026, 12, 3, 10, 30);
      final UserProfile original = UserProfile(name: 'Aarav', createdAt: created);

      final UserProfile restored = UserProfile.fromJson(original.toJson());
      expect(restored, original);
      expect(restored.normalizedName, 'aarav');

      final UserProfile renamed = restored.copyWith(name: 'Aarav Sharma');
      expect(renamed.name, 'Aarav Sharma');
      expect(renamed.createdAt, created);
    });

    test('Expense, DayRecord, MonthIncome, RecurringTemplate & UserExpenseData round trip', () {
      final DateTime expenseTime = DateTime(2026, 12, 3, 14, 15);
      final DateTime salaryDate = DateTime(2026, 12, 1, 9, 0);

      final Expense expense = Expense(
        id: 'exp-1',
        category: ExpenseCategory.groceries,
        amount: 645.50,
        mode: PaymentMode.upi,
        time: expenseTime,
      );
      expect(Expense.fromJson(expense.toJson()), expense);

      final DayRecord dayRecord = DayRecord(
        dateKey: '2026-12-03',
        closed: true,
        expenses: <Expense>[expense],
      );
      expect(DayRecord.fromJson(dayRecord.toJson()), dayRecord);
      expect(dayRecord.totalSpent, 645.50);

      final MonthIncome income = MonthIncome(
        monthKey: '2026-12',
        salary: 75000,
        salaryDate: salaryDate,
      );
      expect(MonthIncome.fromJson(income.toJson()), income);

      final RecurringTemplate template = const RecurringTemplate(
        id: 'rec-1',
        title: 'Broadband',
        category: ExpenseCategory.bills,
        amount: 999,
        mode: PaymentMode.card,
      );
      expect(RecurringTemplate.fromJson(template.toJson()), template);

      final UserExpenseData snapshot = UserExpenseData(
        days: <String, DayRecord>{'2026-12-03': dayRecord},
        months: <String, MonthIncome>{'2026-12': income},
        recurring: <RecurringTemplate>[template],
      );
      final UserExpenseData restored = UserExpenseData.fromJson(
        snapshot.toJson(),
      );
      expect(restored, snapshot);
    });
  });

  group('StorageService resilience & key layout', () {
    test('safely handles corrupted JSON for profiles and user data', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageService.profilesKey: '{not valid json',
        'expense_vamsi': 'corrupted{{{json',
      });

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final StorageService storage = StorageService(prefs);

      final List<UserProfile> profiles = await storage.loadProfiles();
      final UserExpenseData data = await storage.loadUserData('Vamsi');

      expect(profiles, isEmpty);
      expect(data, UserExpenseData.empty());
    });
  });

  group('ExpenseProvider data isolation & business rules', () {
    test('isolates data between two names and normalizes casing/spaces', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final StorageService storage = StorageService(prefs);
      final ExpenseProvider provider = ExpenseProvider(storage);
      await provider.init();

      // User 1: Alice logs expenses without a salary first.
      await provider.loginAs('Alice');
      final Expense? aliceExpense = provider.addExpense(
        category: ExpenseCategory.food,
        amount: 250,
        mode: PaymentMode.upi,
        dateKey: '2026-12-03',
        time: DateTime(2026, 12, 3, 13, 0),
      );
      expect(aliceExpense, isNotNull);
      expect(provider.daySpent('2026-12-03'), 250);
      expect(provider.monthBalance('2026-12'), -250);

      provider.setSalary(
        monthKey: '2026-12',
        salary: 50000,
        salaryDate: DateTime(2026, 12, 5),
      );
      expect(provider.monthBalance('2026-12'), 49750);

      provider.addRecurring(
        title: 'Metro Pass',
        category: ExpenseCategory.travel,
        amount: 1200,
        mode: PaymentMode.card,
      );
      provider.closeDay('2026-12-03');

      // Closed day rejects new expenses and deletes until reopened.
      expect(
        provider.addExpense(
          category: ExpenseCategory.other,
          amount: 100,
          mode: PaymentMode.cash,
          dateKey: '2026-12-03',
        ),
        isNull,
      );
      expect(provider.deleteExpense('2026-12-03', aliceExpense!.id), isFalse);

      // User 2: Bob has a completely clean isolated slate.
      await provider.loginAs('Bob');
      expect(provider.totalSpent, 0);
      expect(provider.daysMap, isEmpty);
      expect(provider.monthsMap, isEmpty);
      expect(provider.recurringTemplates, isEmpty);

      provider.addExpense(
        category: ExpenseCategory.rent,
        amount: 15000,
        mode: PaymentMode.upi,
        dateKey: '2026-12-03',
        time: DateTime(2026, 12, 3, 10, 0),
      );
      expect(provider.daySpent('2026-12-03'), 15000);
      await provider.flush();

      // Switch back to Alice using different casing/whitespace.
      await provider.loginAs('  alice  ');
      expect(provider.daySpent('2026-12-03'), 250);
      expect(provider.monthBalance('2026-12'), 49750);
      expect(provider.isDayClosed('2026-12-03'), isTrue);
      expect(provider.recurringTemplates.length, 1);

      // Reopen Alice's day -> delete & restore works again.
      provider.reopenDay('2026-12-03');
      expect(provider.deleteExpense('2026-12-03', aliceExpense.id), isTrue);
      expect(provider.daySpent('2026-12-03'), 0);
      expect(provider.restoreExpense('2026-12-03', aliceExpense), isTrue);
      expect(provider.daySpent('2026-12-03'), 250);

      // Logout clears active user without wiping stored data.
      await provider.logout();
      expect(provider.isLoggedIn, isFalse);
      expect(provider.profiles.length, 2);
      expect(prefs.containsKey('expense_alice'), isTrue);
      expect(prefs.containsKey('expense_bob'), isTrue);
    });
  });
}
