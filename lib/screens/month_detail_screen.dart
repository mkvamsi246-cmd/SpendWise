import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/day_record.dart';
import '../models/expense.dart';
import '../models/month_summary.dart';
import '../providers/expense_provider.dart';
import '../services/analytics_service.dart';
import '../services/toast_service.dart';
import '../widgets/app_card.dart';
import '../widgets/days_list.dart';
import '../widgets/empty_state.dart';
import '../widgets/responsive_center.dart';

/// Level 2 & 3 History drill-down: month totals + expandable day-by-day expenses.
class MonthDetailScreen extends StatefulWidget {
  const MonthDetailScreen({
    super.key,
    required this.monthKey,
  });

  final String monthKey;

  @override
  State<MonthDetailScreen> createState() => _MonthDetailScreenState();
}

class _MonthDetailScreenState extends State<MonthDetailScreen> {
  final Set<String> _expandedDays = <String>{};

  void _toggleDay(String dateKey) {
    Haptics.selection();
    setState(() {
      if (!_expandedDays.remove(dateKey)) {
        _expandedDays.add(dateKey);
      }
    });
  }

  void _deleteExpenseWithUndo(
    ExpenseProvider provider,
    String dateKey,
    Expense expense,
  ) {
    final int originalIndex = provider.indexOfExpense(dateKey, expense.id);
    if (!provider.deleteExpense(dateKey, expense.id)) return;
    Haptics.medium();

    ToastService.show(
      context,
      message:
          'Deleted ${expense.category.label} (${Formatters.currency(expense.amount)})',
      onUndo: () {
        provider.restoreExpense(dateKey, expense, index: originalIndex);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;

    final List<MonthSummary> all = AnalyticsService.buildMonthSummaries(
      provider.daysMap,
      provider.monthsMap,
    );
    final MonthSummary summary = all.firstWhere(
      (MonthSummary s) => s.monthKey == widget.monthKey,
      orElse:
          () => MonthSummary(
            monthKey: widget.monthKey,
            year: DateTime.now().year,
            month: DateTime.now().month,
            spent: 0,
            salary: provider.monthSalary(widget.monthKey),
            balance: provider.monthBalance(widget.monthKey),
            expenseCount: 0,
            closedDayCount: 0,
          ),
    );

    final String title = Formatters.monthLabelFromKey(widget.monthKey);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(title),
      ),
      body: SafeArea(
        child: ResponsiveCenter(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Hero(
                  tag: 'month_hero_${widget.monthKey}',
                  child: Material(
                    color: Colors.transparent,
                    child: MonthSummaryCardContent(summary: summary),
                  ),
                ),
              ),
              Expanded(
                child:
                    summary.days.isEmpty
                        ? const EmptyState(
                          icon: Icons.receipt_long_rounded,
                          title: 'No daily expenses in this month',
                          subtitle:
                              'Only a salary record exists for this month so far.',
                        )
                        : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          itemCount: summary.days.length,
                          itemBuilder: (BuildContext context, int index) {
                            final DayRecord day = summary.days[index];
                            final bool expanded = _expandedDays.contains(
                              day.dateKey,
                            );
                            final DateTime? parsed = Formatters.parseDayKey(
                              day.dateKey,
                            );
                            final String dateLabel =
                                parsed != null
                                    ? Formatters.dayMonthYear(parsed)
                                    : day.dateKey;
                            final String weekday =
                                parsed != null
                                    ? Formatters.dayName(parsed)
                                    : '';

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: AppCard(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: <Widget>[
                                    InkWell(
                                      borderRadius: BorderRadius.circular(
                                        AppLayout.cardRadius,
                                      ),
                                      onTap: () => _toggleDay(day.dateKey),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 15,
                                        ),
                                        child: Row(
                                          children: <Widget>[
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: <Widget>[
                                                  Row(
                                                    children: <Widget>[
                                                      Text(
                                                        dateLabel,
                                                        style: textTheme
                                                            .titleSmall
                                                            ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                      ),
                                                      if (day.closed) ...<
                                                        Widget
                                                      >[
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        const Icon(
                                                          Icons.lock_rounded,
                                                          size: 14,
                                                          color:
                                                              AppColors.accent,
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '$weekday • ${day.expenses.length} item(s)',
                                                    style: textTheme.bodySmall,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              Formatters.currency(
                                                day.totalSpent,
                                              ),
                                              style: textTheme.titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(width: 6),
                                            AnimatedRotation(
                                              turns: expanded ? 0.5 : 0.0,
                                              duration: const Duration(
                                                milliseconds: 220,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              child: const Icon(
                                                Icons
                                                    .keyboard_arrow_down_rounded,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    AnimatedSize(
                                      duration: const Duration(
                                        milliseconds: 240,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      alignment: Alignment.topCenter,
                                      child:
                                          expanded
                                              ? _ExpandedDayRecords(
                                                day: day,
                                                onDelete:
                                                    (Expense expense) =>
                                                        _deleteExpenseWithUndo(
                                                          provider,
                                                          day.dateKey,
                                                          expense,
                                                        ),
                                                onToggleLock:
                                                    () =>
                                                        day.closed
                                                            ? DayActions
                                                                .reopenDayFlow(
                                                                  context,
                                                                  day.dateKey,
                                                                )
                                                            : DayActions
                                                                .closeDayFlow(
                                                                  context,
                                                                  day.dateKey,
                                                                ),
                                              )
                                              : const SizedBox.shrink(),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpandedDayRecords extends StatelessWidget {
  const _ExpandedDayRecords({
    required this.day,
    required this.onDelete,
    required this.onToggleLock,
  });

  final DayRecord day;
  final ValueChanged<Expense> onDelete;
  final VoidCallback onToggleLock;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<Expense> items = day.expenses.reversed.toList();

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppLayout.cardRadius),
        ),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                day.closed ? 'Closed day (read-only)' : 'Open day',
                style: textTheme.labelSmall?.copyWith(
                  color: day.closed ? AppColors.accent : AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              TextButton.icon(
                onPressed: onToggleLock,
                icon: Icon(
                  day.closed ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                  size: 15,
                ),
                label: Text(day.closed ? 'Reopen day' : 'Close day'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'No expenses recorded on this day.',
                style: textTheme.bodySmall,
              ),
            )
          else
            ...items.map((Expense expense) {
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: expense.category.softColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        expense.category.icon,
                        size: 17,
                        color: expense.category.color,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            expense.category.label,
                            style: textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${expense.mode.label} • ${Formatters.time(expense.time)}',
                            style: textTheme.bodySmall?.copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      Formatters.currency(expense.amount),
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!day.closed)
                      IconButton(
                        tooltip: 'Delete expense',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => onDelete(expense),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                          color: AppColors.danger,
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

/// Shared Level 1 / Level 2 Hero card layout for a [MonthSummary].
class MonthSummaryCardContent extends StatelessWidget {
  const MonthSummaryCardContent({
    super.key,
    required this.summary,
    this.onTap,
  });

  final MonthSummary summary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String monthTitle = Formatters.monthLabelFromKey(summary.monthKey);
    final double ratio = summary.spentRatio.clamp(0.0, 1.0);
    final Color barColor =
        summary.spentRatio > 0.90
            ? AppColors.danger
            : (summary.spentRatio > 0.75
                ? AppColors.warning
                : AppColors.primary);

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  monthTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!summary.hasSalary)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Salary not added',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Text(
                  '${(summary.spentRatio * 100).round()}% used',
                  style: textTheme.labelSmall?.copyWith(
                    color: barColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (onTap != null) ...<Widget>[
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Spent', style: textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      Formatters.currency(summary.spent),
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text('Received', style: textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      summary.hasSalary
                          ? Formatters.currency(summary.salary!)
                          : 'Salary not added',
                      style: textTheme.titleSmall?.copyWith(
                        color:
                            summary.hasSalary
                                ? AppColors.accent
                                : AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: summary.hasSalary ? ratio : (summary.spent > 0 ? 1.0 : 0.0),
              minHeight: 7,
              backgroundColor: AppColors.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(
                summary.hasSalary ? barColor : AppColors.border,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
