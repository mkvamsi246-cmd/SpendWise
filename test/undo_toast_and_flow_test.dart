import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendwise/core/categories.dart';
import 'package:spendwise/core/formatters.dart';
import 'package:spendwise/models/expense.dart';
import 'package:spendwise/models/payment_mode.dart';
import 'package:spendwise/providers/expense_provider.dart';
import 'package:spendwise/screens/add_expense_tab.dart';
import 'package:spendwise/services/storage_service.dart';
import 'package:spendwise/services/toast_service.dart';
import 'package:spendwise/widgets/gradient_button.dart';
import 'package:spendwise/widgets/undo_toast.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('en_IN');
  });

  tearDown(() {
    ToastService.dismiss();
  });

  Future<ExpenseProvider> createProvider() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final StorageService storage = StorageService(prefs);
    final ExpenseProvider provider = ExpenseProvider(storage);
    await provider.init();
    await provider.loginAs('Vamsi');
    addTearDown(provider.dispose);
    return provider;
  }

  Widget wrapWithApp(ExpenseProvider provider, Widget child) {
    return ChangeNotifierProvider<ExpenseProvider>.value(
      value: provider,
      child: MaterialApp(
        home: Scaffold(body: SafeArea(child: child)),
      ),
    );
  }

  testWidgets('Undo of addExpense removes the newly added record and restores totals', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final ExpenseProvider provider = await createProvider();
    final String todayKey = Formatters.dayKey(DateTime.now());

    await tester.pumpWidget(wrapWithApp(provider, const AddExpenseTab()));
    await tester.pumpAndSettle();

    expect(provider.daySpent(todayKey), 0);

    // Enter amount and tap Add expense.
    await tester.enterText(find.byType(TextFormField), '450');
    await tester.pump();
    final Finder addButton = find.widgetWithText(GradientButton, 'Add expense');
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(provider.daySpent(todayKey), 450);
    expect(provider.dayRecord(todayKey).expenses.length, 1);
    expect(find.byType(UndoToast), findsOneWidget);
    expect(find.text('UNDO'), findsOneWidget);

    // Tap UNDO on the overlay toast.
    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();

    expect(provider.daySpent(todayKey), 0);
    expect(provider.dayRecord(todayKey).expenses, isEmpty);
    expect(find.byType(UndoToast), findsNothing);
    await provider.flush();
  });

  testWidgets(
    'Undo of swipe-to-delete restores exact id, exact list position, and exact totals',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(480, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final ExpenseProvider provider = await createProvider();
      final DateTime now = DateTime.now();
      final String todayKey = Formatters.dayKey(now);

      final Expense first = provider.addExpense(
        category: ExpenseCategory.food,
        amount: 100,
        mode: PaymentMode.cash,
        dateKey: todayKey,
        time: now.subtract(const Duration(minutes: 20)),
      )!;
      final Expense middle = provider.addExpense(
        category: ExpenseCategory.travel,
        amount: 250,
        mode: PaymentMode.upi,
        dateKey: todayKey,
        time: now.subtract(const Duration(minutes: 10)),
      )!;
      final Expense last = provider.addExpense(
        category: ExpenseCategory.bills,
        amount: 500,
        mode: PaymentMode.card,
        dateKey: todayKey,
        time: now,
      )!;

      await tester.pumpWidget(wrapWithApp(provider, const AddExpenseTab()));
      await tester.pumpAndSettle();

      expect(provider.daySpent(todayKey), 850);

      // Scroll the main vertical ListView until the middle Dismissible is built and visible.
      final Finder middleDismissible = find.byKey(ValueKey<String>(middle.id));
      final Finder verticalScrollable =
          find.descendant(
            of: find.byType(AddExpenseTab),
            matching: find.byType(Scrollable),
          ).first;
      await tester.scrollUntilVisible(
        middleDismissible,
        200.0,
        scrollable: verticalScrollable,
      );
      await tester.ensureVisible(middleDismissible);
      await tester.pumpAndSettle();

      await tester.drag(middleDismissible, const Offset(-500, 0));
      // Dismissible takes ~500ms (200ms move + 300ms resize); pump 800ms so
      // onDismissed fires while UndoToast (4s) is still active.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(provider.daySpent(todayKey), 600);
      expect(
        provider.dayRecord(todayKey).expenses.map((Expense e) => e.id).toList(),
        <String>[first.id, last.id],
      );
      expect(find.byType(UndoToast), findsOneWidget);

      // Tap UNDO and verify exact ID, exact index (1), and exact total (850).
      await tester.tap(find.text('UNDO'));
      await tester.pumpAndSettle();

      final List<Expense> restoredList = provider.dayRecord(todayKey).expenses;
      expect(restoredList.length, 3);
      expect(restoredList[1].id, middle.id);
      expect(restoredList[1].amount, 250);
      expect(
        restoredList.map((Expense e) => e.id).toList(),
        <String>[first.id, middle.id, last.id],
      );
      expect(provider.daySpent(todayKey), 850);
      await provider.flush();
    },
  );

  testWidgets('New UndoToast replaces the previous one and auto-dismisses after 4 seconds', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            return Scaffold(
              body: Column(
                children: <Widget>[
                  ElevatedButton(
                    onPressed: () {
                      ToastService.show(context, message: 'First toast');
                    },
                    child: const Text('Show 1'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      ToastService.show(context, message: 'Second toast');
                    },
                    child: const Text('Show 2'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Show 1'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('First toast'), findsOneWidget);

    // Show second toast before 4 seconds elapse -> replaces first toast.
    await tester.tap(find.text('Show 2'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('First toast'), findsNothing);
    expect(find.text('Second toast'), findsOneWidget);

    // Wait 4 seconds + reverse animation -> auto-dismisses.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Second toast'), findsNothing);
  });
}
