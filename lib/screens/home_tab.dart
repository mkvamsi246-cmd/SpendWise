import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/day_record.dart';
import '../models/insight.dart';
import '../providers/expense_provider.dart';
import '../services/analytics_service.dart';
import '../services/insights_service.dart';
import '../widgets/animated_counter.dart';
import '../widgets/app_card.dart';
import '../widgets/category_donut_chart.dart';
import '../widgets/daily_spend_bar_chart.dart';
import '../widgets/days_list.dart';
import '../widgets/empty_state.dart';
import '../widgets/heatmap_calendar.dart';
import '../widgets/insights_carousel.dart';
import '../widgets/salary_card.dart';

/// Home analytics dashboard with hero totals, wrap-up launcher, insights, charts, and heatmap.
class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.onOpenAdd,
    required this.onFirstSalaryAdded,
    required this.onWrapUpMonth,
  });

  final VoidCallback onOpenAdd;
  final VoidCallback onFirstSalaryAdded;
  final ValueChanged<String> onWrapUpMonth;

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;

    final DateTime now = DateTime.now();
    final String todayKey = Formatters.dayKey(now);
    final String monthKey = Formatters.monthKey(now);

    final DayRecord todayRecord = provider.dayRecord(todayKey);
    final double totalSpent = AnalyticsService.totalSpent(provider.daysMap);
    final double monthSpent = AnalyticsService.monthSpent(
      provider.daysMap,
      monthKey,
    );
    final double todaySpent = todayRecord.totalSpent;
    final bool hasSalary = provider.monthSalary(monthKey) != null;
    final bool hasAnyExpenses = totalSpent > 0;
    final bool canWrapUp = monthSpent > 0 || hasSalary;

    final List<CategoryBreakdown> monthBreakdown =
        AnalyticsService.categoryBreakdown(provider.daysMap, monthKey: monthKey);
    final bool usingMonthScope = monthBreakdown.isNotEmpty;
    final List<CategoryBreakdown> breakdown =
        usingMonthScope
            ? monthBreakdown
            : AnalyticsService.categoryBreakdown(provider.daysMap);

    final List<Insight> insights = InsightsService.generate(
      provider.daysMap,
      provider.monthsMap,
      now: now,
    );

    return ListView(
      padding: AppLayout.screenPadding,
      children: <Widget>[
        // Hero card: Total spent so far + this month + today
        AppCard(
          gradient: AppColors.primaryGradient,
          borderColor: null,
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Total spent so far',
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withAlpha(220),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.white.withAlpha(38),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap:
                          todayRecord.closed
                              ? () => DayActions.reopenDayFlow(context, todayKey)
                              : () => DayActions.closeDayFlow(context, todayKey),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              todayRecord.closed
                                  ? Icons.lock_rounded
                                  : Icons.lock_open_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              todayRecord.closed ? 'Day Closed' : 'Close day',
                              style: textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AnimatedCounter(
                  value: totalSpent,
                  style: textTheme.headlineLarge?.copyWith(
                    color: Colors.white,
                    fontSize: 32,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _HeroStat(
                      label: 'This month',
                      value: Formatters.currency(monthSpent),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 30,
                    color: Colors.white.withAlpha(60),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: _HeroStat(
                        label: 'Today',
                        value: Formatters.currency(todaySpent),
                      ),
                    ),
                  ),
                ],
              ),
              if (canWrapUp) ...<Widget>[
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => onWrapUpMonth(monthKey),
                    icon: const Icon(Icons.auto_stories_rounded, size: 18),
                    label: const Text('Wrap up month'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withAlpha(110)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ).animate().fadeIn(duration: 260.ms).slideY(begin: 0.03, end: 0),

        if (hasSalary) ...<Widget>[
          const SizedBox(height: 14),
          SalaryCard(
            monthKey: monthKey,
            onFirstSalaryAdded: onFirstSalaryAdded,
          ).animate().fadeIn(delay: 60.ms, duration: 260.ms),
        ],

        if (!hasAnyExpenses) ...<Widget>[
          const SizedBox(height: 16),
          EmptyState(
            icon: Icons.insights_rounded,
            title: 'Your spending insights live here',
            subtitle:
                'Log your first expense to unlock category charts, daily trends, heatmap, and smart insights.',
            actionLabel: 'Add expense',
            onAction: onOpenAdd,
          ),
        ] else ...<Widget>[
          if (insights.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            InsightsCarousel(insights: insights)
                .animate()
                .fadeIn(delay: 90.ms, duration: 260.ms),
          ],
          if (breakdown.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            CategoryDonutChart(
              breakdown: breakdown,
              title: 'Spending by Category',
              subtitle:
                  usingMonthScope
                      ? Formatters.monthLabel(now)
                      : 'All time',
            ).animate().fadeIn(delay: 120.ms, duration: 260.ms),
          ],
          const SizedBox(height: 16),
          DailySpendBarChart(daysMap: provider.daysMap)
              .animate()
              .fadeIn(delay: 150.ms, duration: 260.ms),
          const SizedBox(height: 16),
          HeatmapCalendar(daysMap: provider.daysMap, initialMonth: now)
              .animate()
              .fadeIn(delay: 180.ms, duration: 260.ms),
          if (breakdown.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _TopCategoriesCard(breakdown: breakdown)
                .animate()
                .fadeIn(delay: 210.ms, duration: 260.ms),
          ],
          const SizedBox(height: 24),
        ],
      ],
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            color: Colors.white.withAlpha(200),
            fontSize: 11.5,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _TopCategoriesCard extends StatelessWidget {
  const _TopCategoriesCard({required this.breakdown});

  final List<CategoryBreakdown> breakdown;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<CategoryBreakdown> top = breakdown.take(6).toList();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Top categories', style: textTheme.titleMedium),
          const SizedBox(height: 14),
          ...top.map((CategoryBreakdown item) {
            final int pct = (item.percent * 100).round();
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: item.category.softColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          item.category.icon,
                          size: 18,
                          color: item.category.color,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.category.label,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            '$pct% • ${Formatters.currency(item.amount)}',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: item.percent.clamp(0.0, 1.0),
                      ),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutCubic,
                      builder: (BuildContext _, double value, Widget? __) {
                        return LinearProgressIndicator(
                          value: value,
                          minHeight: 7,
                          backgroundColor: AppColors.surfaceMuted,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            item.category.color,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
