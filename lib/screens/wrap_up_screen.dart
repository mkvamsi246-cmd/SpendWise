import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/day_record.dart';
import '../models/insight.dart';
import '../providers/expense_provider.dart';
import '../services/analytics_service.dart';
import '../services/insights_service.dart';
import '../widgets/animated_counter.dart';
import '../widgets/gradient_button.dart';
import '../widgets/responsive_center.dart';

/// Full-screen 6-page story summarizing a month's spending, balance, and insights.
///
/// Pops with `true` when the user taps `View history`, or `false` otherwise.
class WrapUpScreen extends StatefulWidget {
  const WrapUpScreen({
    super.key,
    required this.monthKey,
  });

  final String monthKey;

  @override
  State<WrapUpScreen> createState() => _WrapUpScreenState();
}

class _WrapUpScreenState extends State<WrapUpScreen> {
  static const int _pageCount = 6;

  static const List<LinearGradient> _pageGradients = <LinearGradient>[
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF4F46E5), Color(0xFF7C3AED)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF059669), Color(0xFF0D9488)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFFD97706), Color(0xFFEA580C)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF0284C7), Color(0xFF4F46E5)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF312E81), Color(0xFF6D28D9)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF3730A3), Color(0xFF059669)],
    ),
  ];

  late final PageController _pageController;
  late final ConfettiController _confettiController;
  int _currentPage = 0;
  bool _celebrated = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    if (index < 0 || index >= _pageCount) return;
    Haptics.selection();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleTapNavigation(TapUpDetails details, double width, bool savedMoney) {
    final bool tappedLeft = details.localPosition.dx < width * 0.35;
    if (tappedLeft) {
      _goToPage(_currentPage - 1);
    } else if (_currentPage < _pageCount - 1) {
      _goToPage(_currentPage + 1);
    }
    if (savedMoney && !_celebrated && _currentPage == _pageCount - 1) {
      _celebrated = true;
      _confettiController.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;

    final String monthKey = widget.monthKey;
    final String monthTitle = Formatters.monthLabelFromKey(monthKey);
    final double? salary = provider.monthSalary(monthKey);
    final double spent = provider.monthSpent(monthKey);
    final double balance = provider.monthBalance(monthKey);
    final bool savedMoney = salary != null && balance > 0;

    final List<CategoryBreakdown> topCategories =
        AnalyticsService.categoryBreakdown(
          provider.daysMap,
          monthKey: monthKey,
        ).take(3).toList();

    final DayRecord? biggestDay = AnalyticsService.biggestDayInMonth(
      provider.daysMap,
      monthKey,
    );
    final WeekdaySpend? busiestWeekday = AnalyticsService.busiestWeekdayInMonth(
      provider.daysMap,
      monthKey,
    );

    final DateTime now = DateTime.now();
    final DateTime? monthDate = Formatters.parseMonthKey(monthKey);
    final int daysInMonth =
        monthDate != null
            ? DateUtils.getDaysInMonth(monthDate.year, monthDate.month)
            : 30;
    final bool isCurrentMonth =
        monthDate != null &&
        now.year == monthDate.year &&
        now.month == monthDate.month;
    final int elapsedDays = (isCurrentMonth ? now.day : daysInMonth).clamp(1, 31);
    final double dailyAverage = spent / elapsedDays;
    final int? daysLasted = AnalyticsService.daysSalaryLasted(
      provider.daysMap,
      provider.monthsMap,
      monthKey,
      referenceDate: now,
    );

    final List<Insight> insights = InsightsService.generate(
      provider.daysMap,
      provider.monthsMap,
      now: monthDate != null && !isCurrentMonth
          ? DateTime(monthDate.year, monthDate.month, daysInMonth)
          : now,
    );

    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(gradient: _pageGradients[_currentPage]),
        child: Stack(
          children: <Widget>[
            SafeArea(
              child: ResponsiveCenter(
                child: Column(
                  children: <Widget>[
                    // Top segmented progress bar + header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                      child: Column(
                        children: <Widget>[
                          Row(
                            children: List<Widget>.generate(_pageCount, (
                              int index,
                            ) {
                              final bool filled = index <= _currentPage;
                              return Expanded(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 240),
                                  height: 4,
                                  margin: EdgeInsets.only(
                                    right: index == _pageCount - 1 ? 0 : 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        filled
                                            ? Colors.white
                                            : Colors.white.withAlpha(75),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '$monthTitle Wrap-up',
                                  style: textTheme.titleSmall?.copyWith(
                                    color: Colors.white.withAlpha(230),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Close wrap-up',
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                onPressed: () => Navigator.of(context).pop(false),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Story pages with left/right tap navigation
                    Expanded(
                      child: LayoutBuilder(
                        builder: (
                          BuildContext context,
                          BoxConstraints constraints,
                        ) {
                          return GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTapUp:
                                (TapUpDetails details) => _handleTapNavigation(
                                  details,
                                  constraints.maxWidth,
                                  savedMoney,
                                ),
                            child: PageView(
                              controller: _pageController,
                              onPageChanged: (int page) {
                                setState(() => _currentPage = page);
                                if (savedMoney &&
                                    !_celebrated &&
                                    page == _pageCount - 1) {
                                  _celebrated = true;
                                  _confettiController.play();
                                }
                              },
                              children: <Widget>[
                                _SalaryVsSpentPage(
                                  monthTitle: monthTitle,
                                  salary: salary,
                                  spent: spent,
                                  balance: balance,
                                ),
                                _TopCategoriesPage(
                                  categories: topCategories,
                                ),
                                _PeakDaysPage(
                                  biggestDay: biggestDay,
                                  busiestWeekday: busiestWeekday,
                                ),
                                _PaceAndRunwayPage(
                                  dailyAverage: dailyAverage,
                                  daysLasted: daysLasted,
                                  hasSalary: salary != null,
                                  activeDaysCount: provider.daysMap.keys
                                      .where((String k) => k.startsWith(monthKey))
                                      .length,
                                ),
                                _InsightsStoryPage(insights: insights),
                                _ClosingStoryPage(
                                  monthTitle: monthTitle,
                                  savedMoney: savedMoney,
                                  balance: balance,
                                  onViewHistory:
                                      () => Navigator.of(context).pop(true),
                                  onDone:
                                      () => Navigator.of(context).pop(false),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        _currentPage < _pageCount - 1
                            ? 'Tap left or right to navigate (${_currentPage + 1}/$_pageCount)'
                            : 'Wrap-up complete',
                        style: textTheme.bodySmall?.copyWith(
                          color: Colors.white.withAlpha(190),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (savedMoney)
              Align(
                alignment: Alignment.topCenter,
                child: IgnorePointer(
                  child: ConfettiWidget(
                    confettiController: _confettiController,
                    blastDirectionality: BlastDirectionality.explosive,
                    shouldLoop: false,
                    numberOfParticles: 28,
                    gravity: 0.25,
                    colors: const <Color>[
                      Colors.white,
                      AppColors.accent,
                      AppColors.warning,
                      AppColors.primaryLight,
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SalaryVsSpentPage extends StatelessWidget {
  const _SalaryVsSpentPage({
    required this.monthTitle,
    required this.salary,
    required this.spent,
    required this.balance,
  });

  final String monthTitle;
  final double? salary;
  final double spent;
  final double balance;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double ratio =
        salary != null && salary! > 0
            ? (spent / salary!).clamp(0.0, 1.0)
            : (spent > 0 ? 1.0 : 0.0);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            monthTitle,
            style: textTheme.titleMedium?.copyWith(
              color: Colors.white.withAlpha(220),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Salary vs Spent',
            style: textTheme.headlineMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: 196,
            height: 196,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: ratio),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double value, Widget? child) {
                return Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    SizedBox(
                      width: 184,
                      height: 184,
                      child: CircularProgressIndicator(
                        value: value,
                        strokeWidth: 14,
                        strokeCap: StrokeCap.round,
                        backgroundColor: Colors.white.withAlpha(45),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'Spent',
                          style: textTheme.bodySmall?.copyWith(
                            color: Colors.white.withAlpha(210),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedCounter(
                              value: spent,
                              style: textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 28),
          _StoryGlassBox(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: <Widget>[
                _StoryStat(
                  label: 'Salary',
                  value:
                      salary != null ? Formatters.currency(salary!) : 'Not set',
                ),
                _StoryStat(
                  label: balance >= 0 ? 'Saved' : 'Overspent',
                  value:
                      salary != null
                          ? Formatters.currency(balance.abs())
                          : Formatters.currency(spent),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopCategoriesPage extends StatelessWidget {
  const _TopCategoriesPage({required this.categories});

  final List<CategoryBreakdown> categories;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Top 3 Categories',
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            'Where most of your money went',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: Colors.white.withAlpha(215),
            ),
          ),
          const SizedBox(height: 26),
          if (categories.isEmpty)
            _StoryGlassBox(
              child: Text(
                'No expenses recorded for this month yet.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: Colors.white),
              ),
            )
          else
            ...List<Widget>.generate(categories.length, (int i) {
              final CategoryBreakdown item = categories[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _StoryGlassBox(
                  child: Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.white.withAlpha(45),
                        child: Text(
                          '#${i + 1}',
                          style: textTheme.titleSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.category.label,
                              style: textTheme.titleMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              '${(item.percent * 100).round()}% of month spend',
                              style: textTheme.bodySmall?.copyWith(
                                color: Colors.white.withAlpha(210),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        Formatters.currency(item.amount),
                        style: textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _PeakDaysPage extends StatelessWidget {
  const _PeakDaysPage({
    required this.biggestDay,
    required this.busiestWeekday,
  });

  final DayRecord? biggestDay;
  final WeekdaySpend? busiestWeekday;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime? biggestDate =
        biggestDay != null
            ? Formatters.parseDayKey(biggestDay!.dateKey)
            : null;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Peak Spending',
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 24),
          _StoryGlassBox(
            child: Column(
              children: <Widget>[
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: Colors.white,
                  size: 34,
                ),
                const SizedBox(height: 8),
                Text(
                  'Biggest spending day',
                  style: textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withAlpha(220),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  biggestDay != null
                      ? Formatters.currency(biggestDay!.totalSpent)
                      : '₹0',
                  style: textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (biggestDate != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    '${Formatters.dayName(biggestDate)}, ${Formatters.dayMonthYear(biggestDate)}',
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.white.withAlpha(220),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _StoryGlassBox(
            child: Column(
              children: <Widget>[
                const Icon(
                  Icons.calendar_today_rounded,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  'Busiest weekday',
                  style: textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withAlpha(220),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  busiestWeekday?.weekdayName ?? 'No data yet',
                  style: textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (busiestWeekday != null)
                  Text(
                    '${Formatters.currency(busiestWeekday!.amount)} across ${busiestWeekday!.expenseCount} item(s)',
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.white.withAlpha(220),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaceAndRunwayPage extends StatelessWidget {
  const _PaceAndRunwayPage({
    required this.dailyAverage,
    required this.daysLasted,
    required this.hasSalary,
    required this.activeDaysCount,
  });

  final double dailyAverage;
  final int? daysLasted;
  final bool hasSalary;
  final int activeDaysCount;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Your Daily Pace',
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 24),
          _StoryGlassBox(
            child: Column(
              children: <Widget>[
                Text(
                  'Daily average',
                  style: textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withAlpha(220),
                  ),
                ),
                const SizedBox(height: 6),
                AnimatedCounter(
                  value: dailyAverage,
                  style: textTheme.headlineLarge?.copyWith(
                    color: Colors.white,
                    fontSize: 34,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _StoryGlassBox(
            child: Column(
              children: <Widget>[
                Text(
                  hasSalary ? 'How long your money lasted' : 'Active spend days',
                  style: textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withAlpha(220),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasSalary
                      ? '${daysLasted ?? 0} day(s)'
                      : '$activeDaysCount day(s) logged',
                  style: textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightsStoryPage extends StatelessWidget {
  const _InsightsStoryPage({required this.insights});

  final List<Insight> insights;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Month Insights',
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 20),
          if (insights.isEmpty)
            _StoryGlassBox(
              child: Text(
                'Keep logging expenses to unlock personalized spending insights.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: Colors.white),
              ),
            )
          else
            ...insights.take(4).map((Insight insight) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _StoryGlassBox(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(insight.icon, color: Colors.white, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              insight.title,
                              style: textTheme.titleSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              insight.message,
                              style: textTheme.bodySmall?.copyWith(
                                color: Colors.white.withAlpha(230),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ClosingStoryPage extends StatelessWidget {
  const _ClosingStoryPage({
    required this.monthTitle,
    required this.savedMoney,
    required this.balance,
    required this.onViewHistory,
    required this.onDone,
  });

  final String monthTitle;
  final bool savedMoney;
  final double balance;
  final VoidCallback onViewHistory;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Icon(
            savedMoney
                ? Icons.celebration_rounded
                : Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 56,
          ),
          const SizedBox(height: 16),
          Text(
            savedMoney ? 'You saved money!' : '$monthTitle wrapped up',
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            savedMoney
                ? 'You finished with ${Formatters.currency(balance)} remaining.'
                : 'Review every day in History or export a detailed PDF anytime.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: Colors.white.withAlpha(225),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 32),
          OutlinedButton(
            onPressed: onViewHistory,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 52),
              side: BorderSide(color: Colors.white.withAlpha(180), width: 1.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppLayout.buttonRadius),
              ),
            ),
            child: const Text(
              'View history',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
          ),
          const SizedBox(height: 12),
          GradientButton(
            label: 'Done',
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF0F172A), Color(0xFF1E293B)],
            ),
            onPressed: onDone,
          ),
        ],
      ),
    );
  }
}

class _StoryGlassBox extends StatelessWidget {
  const _StoryGlassBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(34),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(65)),
      ),
      child: child,
    );
  }
}

class _StoryStat extends StatelessWidget {
  const _StoryStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      children: <Widget>[
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            color: Colors.white.withAlpha(205),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
