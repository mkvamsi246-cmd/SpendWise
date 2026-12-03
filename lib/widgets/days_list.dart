import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/categories.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/day_record.dart';
import '../models/expense.dart';
import '../providers/expense_provider.dart';
import '../services/toast_service.dart';
import 'app_card.dart';
import 'empty_state.dart';
import 'gradient_button.dart';

/// Displays recorded days newest-first with totals and animated lock indicators.
class DaysList extends StatelessWidget {
  const DaysList({
    super.key,
    this.onSelectDay,
    this.onEmptyAction,
  });

  final ValueChanged<DayRecord>? onSelectDay;
  final VoidCallback? onEmptyAction;

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final List<DayRecord> records =
        provider.daysMap.values.toList()
          ..sort((DayRecord a, DayRecord b) => b.dateKey.compareTo(a.dateKey));

    if (records.isEmpty) {
      return EmptyState(
        icon: Icons.calendar_month_rounded,
        title: 'No spending history yet',
        subtitle:
            'Your daily expense logs and closed-day summaries will appear here.',
        actionLabel: onEmptyAction != null ? 'Log first expense' : null,
        onAction: onEmptyAction,
      );
    }

    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListView.separated(
      padding: AppLayout.screenPadding,
      itemCount: records.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (BuildContext context, int index) {
        final DayRecord day = records[index];
        final DateTime? parsed = Formatters.parseDayKey(day.dateKey);
        final String primaryDate =
            parsed != null ? Formatters.dayMonthYear(parsed) : day.dateKey;
        final String dayName =
            parsed != null ? Formatters.dayName(parsed) : '';

        return AppCard(
          onTap: () {
            if (onSelectDay != null) {
              onSelectDay!(day);
            } else {
              DayActions.openDayDetailSheet(context, day.dateKey);
            }
          },
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      primaryDate,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      dayName.isNotEmpty
                          ? '$dayName • ${day.expenses.length} item(s)'
                          : '${day.expenses.length} item(s)',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                Formatters.currency(day.totalSpent),
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return ScaleTransition(scale: animation, child: child);
                },
                child:
                    day.closed
                        ? Padding(
                          key: ValueKey<String>('locked_${day.dateKey}'),
                          padding: const EdgeInsets.only(left: 10),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.accentSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.lock_rounded,
                              size: 16,
                              color: AppColors.accent,
                            ),
                          ),
                        )
                        : const SizedBox.shrink(
                          key: ValueKey<String>('open'),
                        ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Shared Close Day, Reopen Day, and Day Detail modal flows.
abstract final class DayActions {
  static Future<void> closeDayFlow(
    BuildContext context,
    String dateKey,
  ) async {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    final DayRecord record = provider.dayRecord(dateKey);
    if (record.closed) return;

    final DateTime? parsed = Formatters.parseDayKey(dateKey);
    final String friendly =
        parsed != null ? Formatters.friendlyDay(parsed) : dateKey;

    // Zero-expense day requires an extra confirmation first.
    if (record.expenses.isEmpty) {
      final bool? proceedZero = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: const Text('No expenses today?'),
            content: Text(
              'You have 0 records for $friendly. Do you want to close this day with ₹0 spent?',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Yes, continue'),
              ),
            ],
          );
        },
      );
      if (proceedZero != true || !context.mounted) return;
    }

    final ExpenseCategory? topCategory = _computeTopCategory(record.expenses);

    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        final TextTheme textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.maxContentWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Close $friendly?', style: textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'Closing locks this day against edits until you reopen it.',
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    AppCard(
                      color: AppColors.surfaceSubtle,
                      enableShadow: false,
                      child: Column(
                        children: <Widget>[
                          _SummaryRow(
                            label: 'Day total',
                            value: Formatters.currency(record.totalSpent),
                            bold: true,
                          ),
                          const Divider(height: 20),
                          _SummaryRow(
                            label: 'Record count',
                            value: '${record.expenses.length}',
                          ),
                          const Divider(height: 20),
                          _SummaryRow(
                            label: 'Top category',
                            value: topCategory?.label ?? 'None',
                            icon: topCategory?.icon,
                            iconColor: topCategory?.color,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(sheetContext).pop(false),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppLayout.buttonRadius,
                                ),
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GradientButton(
                            label: 'Confirm',
                            icon: Icons.lock_rounded,
                            onPressed: () => Navigator.of(sheetContext).pop(true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    provider.closeDay(dateKey);
    Haptics.success();
    ToastService.show(
      context,
      message: '$friendly closed',
      onUndo: () => provider.reopenDay(dateKey),
    );
  }

  static Future<void> reopenDayFlow(
    BuildContext context,
    String dateKey,
  ) async {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    if (!provider.isDayClosed(dateKey)) return;

    final DateTime? parsed = Formatters.parseDayKey(dateKey);
    final String friendly =
        parsed != null ? Formatters.friendlyDay(parsed) : dateKey;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text('Reopen $friendly?'),
          content: const Text(
            'Reopening allows adding or deleting expenses for this day again.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Reopen day'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    provider.reopenDay(dateKey);
    Haptics.medium();
    ToastService.show(
      context,
      message: '$friendly reopened',
      onUndo: () => provider.closeDay(dateKey),
    );
  }

  static Future<void> openDayDetailSheet(
    BuildContext context,
    String dateKey,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return Consumer<ExpenseProvider>(
          builder: (BuildContext ctx, ExpenseProvider provider, Widget? _) {
            final DayRecord day = provider.dayRecord(dateKey);
            final DateTime? parsed = Formatters.parseDayKey(dateKey);
            final String title =
                parsed != null
                    ? '${Formatters.friendlyDay(parsed)} • ${Formatters.dayMonthYear(parsed)}'
                    : dateKey;
            final TextTheme textTheme = Theme.of(ctx).textTheme;
            final List<Expense> items = day.expenses.reversed.toList();

            return SafeArea(
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: AppLayout.maxContentWidth,
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.border,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(title, style: textTheme.titleMedium),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Total: ${Formatters.currency(day.totalSpent)} • ${day.closed ? 'Closed (read-only)' : 'Open'}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color:
                                          day.closed
                                              ? AppColors.accent
                                              : AppColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (day.closed)
                              TextButton.icon(
                                onPressed: () => reopenDayFlow(ctx, dateKey),
                                icon: const Icon(Icons.lock_open_rounded, size: 18),
                                label: const Text('Reopen day'),
                              )
                            else
                              TextButton.icon(
                                onPressed: () => closeDayFlow(ctx, dateKey),
                                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                                label: const Text('Close day'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (items.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 28),
                            child: EmptyState(
                              icon: Icons.receipt_long_rounded,
                              title: 'No expenses recorded',
                              subtitle: 'This day has ₹0 spent.',
                            ),
                          )
                        else
                          Flexible(
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: items.length,
                              separatorBuilder:
                                  (_, __) => const SizedBox(height: 8),
                              itemBuilder: (BuildContext _, int idx) {
                                final Expense e = items[idx];
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: e.category.softColor,
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: Icon(
                                          e.category.icon,
                                          color: e.category.color,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              e.category.label,
                                              style: textTheme.titleSmall,
                                            ),
                                            Text(
                                              '${e.mode.label} • ${Formatters.time(e.time)}',
                                              style: textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        Formatters.currency(e.amount),
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  static ExpenseCategory? _computeTopCategory(List<Expense> expenses) {
    if (expenses.isEmpty) return null;
    final Map<ExpenseCategory, double> totals = <ExpenseCategory, double>{};
    for (final Expense e in expenses) {
      totals[e.category] = (totals[e.category] ?? 0) + e.amount;
    }
    ExpenseCategory? top;
    double maxVal = -1;
    totals.forEach((ExpenseCategory category, double sum) {
      if (sum > maxVal) {
        maxVal = sum;
        top = category;
      }
    });
    return top;
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.icon,
    this.iconColor,
  });

  final String label;
  final String value;
  final bool bold;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(label, style: textTheme.bodyMedium),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 17, color: iconColor ?? AppColors.primary),
              const SizedBox(width: 6),
            ],
            Text(
              value,
              style: (bold ? textTheme.titleMedium : textTheme.titleSmall)
                  ?.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
