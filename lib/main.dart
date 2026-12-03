import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_theme.dart';
import 'providers/expense_provider.dart';
import 'screens/shell_screen.dart';
import 'screens/storage_recovery_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/storage_service.dart';
import 'widgets/fade_slide_page_route.dart';

/// Named route constants used across SpendWise.
abstract final class AppRoutes {
  static const String welcome = '/welcome';
  static const String shell = '/shell';
  static const String recovery = '/recovery';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Ensure Indian locale formatting symbols are loaded on both Web and Android.
  await initializeDateFormatting('en_IN');

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final StorageService storageService = StorageService(prefs);
  final ExpenseProvider expenseProvider = ExpenseProvider(storageService);
  await expenseProvider.init();

  runApp(
    SpendWiseApp(
      storageService: storageService,
      expenseProvider: expenseProvider,
    ),
  );
}

class SpendWiseApp extends StatelessWidget {
  const SpendWiseApp({
    super.key,
    required this.storageService,
    required this.expenseProvider,
  });

  final StorageService storageService;
  final ExpenseProvider expenseProvider;

  String get _initialRoute {
    if (expenseProvider.hasCorruptedStorage) {
      return AppRoutes.recovery;
    }
    return expenseProvider.isLoggedIn ? AppRoutes.shell : AppRoutes.welcome;
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<StorageService>.value(value: storageService),
        ChangeNotifierProvider<ExpenseProvider>(
          create: (_) => expenseProvider,
        ),
      ],
      child: MaterialApp(
        title: 'SpendWise',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: _initialRoute,
        onGenerateRoute: (RouteSettings settings) {
          switch (settings.name) {
            case AppRoutes.recovery:
              return FadeSlidePageRoute<void>(
                settings: settings,
                builder: (_) => const StorageRecoveryScreen(),
              );
            case AppRoutes.shell:
              return FadeSlidePageRoute<void>(
                settings: settings,
                builder: (_) => const ShellScreen(),
              );
            case AppRoutes.welcome:
            default:
              return FadeSlidePageRoute<void>(
                settings: settings,
                builder: (_) => const WelcomeScreen(),
              );
          }
        },
      ),
    );
  }
}
