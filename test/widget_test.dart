import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendwise/main.dart';
import 'package:spendwise/providers/expense_provider.dart';
import 'package:spendwise/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('en_IN');
  });

  testWidgets('SpendWiseApp starts on WelcomeScreen when no user exists, and skips when last user exists', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final StorageService storage = StorageService(prefs);
    final ExpenseProvider provider = ExpenseProvider(storage);
    await provider.init();

    await tester.pumpWidget(
      SpendWiseApp(storageService: storage, expenseProvider: provider),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('SpendWise'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);

    // Save a last-used profile and relaunch with a fresh ExpenseProvider -> skips WelcomeScreen.
    await provider.loginAs('Vamsi');
    final ExpenseProvider relaunchedProvider = ExpenseProvider(storage);
    await relaunchedProvider.init();
    await tester.pumpWidget(
      SpendWiseApp(
        key: const ValueKey<String>('logged_in'),
        storageService: storage,
        expenseProvider: relaunchedProvider,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hi, Vamsi'), findsOneWidget);
    expect(find.text('Total spent so far'), findsOneWidget);

    // Verify header is at top, body is visible, and bottom nav sits at bottom.
    final Rect headerRect = tester.getRect(find.text('Hi, Vamsi'));
    final Rect heroRect = tester.getRect(find.text('Total spent so far'));
    final Rect navRect = tester.getRect(find.text('Home'));
    expect(headerRect.top, lessThan(heroRect.top));
    expect(heroRect.bottom, lessThan(navRect.top));
  });
}
