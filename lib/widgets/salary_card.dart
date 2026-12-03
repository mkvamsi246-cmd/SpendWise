import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/month_income.dart';
import '../providers/expense_provider.dart';
import '../services/toast_service.dart';
import 'animated_counter.dart';
import 'app_card.dart';
import 'gradient_button.dart';

/// Displays monthly salary, spent, remaining balance, and color-coded budget bar.
class SalaryCard extends StatelessWidget {
  const SalaryCard({
    super.key,
    required this.monthKey,
    this.onFirstSalaryAdded,
  });

  final String monthKey;
  final VoidCallback? onFirstSalaryAdded;

  Color _progressColor(double percent) {
    if (percent > 0.90) return AppColors.danger;
    if (percent > 0.75) return AppColors.warning;
    return AppColors.primary;
  }

  Future<void> _openSalarySheet(BuildContext context) async {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    final MonthIncome? existing = provider.monthIncome(monthKey);

    final double? result = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return _SalaryBottomSheet(
          monthKey: monthKey,
          initialIncome: existing,
        );
      },
    );

    if (result == null || !context.mounted) return;
    if (existing == null) {
      Haptics.success();
      onFirstSalaryAdded?.call();
      ToastService.show(
        context,
        message: 'Salary set to ${Formatters.currency(result)}',
        onUndo: () => provider.restoreSalary(null, monthKey),
      );
    } else {
      ToastService.show(
        context,
        message: 'Salary updated to ${Formatters.currency(result)}',
        onUndo: () => provider.restoreSalary(existing, monthKey),
      );
    }
  }

  void _removeSalary(BuildContext context) {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    final MonthIncome? previous = provider.monthIncome(monthKey);
    if (previous == null) return;

    provider.removeSalary(monthKey);
    Haptics.medium();
    ToastService.show(
      context,
      message: 'Removed salary for ${Formatters.monthLabelFromKey(monthKey)}',
      onUndo: () => provider.restoreSalary(previous, monthKey),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;

    final double? salary = provider.monthSalary(monthKey);
    final double spent = provider.monthSpent(monthKey);
    final double balance = provider.monthBalance(monthKey);
    final double percent = provider.spentPercent(monthKey);
    final bool exhausted = provider.isMonthExhausted(monthKey);

    if (salary == null) {
      return AppCard(
        color: AppColors.primarySoft.withAlpha(140),
        borderColor: AppColors.primary.withAlpha(45),
        onTap: () => _openSalarySheet(context),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Salary received? Add it',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    spent > 0
                        ? '${Formatters.currency(spent)} spent so far in ${Formatters.monthLabelFromKey(monthKey)}'
                        : 'Expenses work without salary — add anytime.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Add',
                style: textTheme.labelMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final Color barColor = _progressColor(percent);
    final int pctLabel = (percent * 100).round();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${Formatters.monthLabelFromKey(monthKey)} Budget',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedCounter(
                        value: balance,
                        style: textTheme.headlineMedium?.copyWith(
                          fontSize: 24,
                          color:
                              exhausted ? AppColors.danger : AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit salary',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _openSalarySheet(context),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
              ),
              IconButton(
                tooltip: 'Remove salary',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _removeSalary(context),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: percent.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double value, Widget? _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 9,
                  backgroundColor: AppColors.surfaceMuted,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricColumn(
                  label: 'Salary',
                  value: Formatters.currency(salary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricColumn(
                  label: 'Spent ($pctLabel%)',
                  value: Formatters.currency(spent),
                  valueColor: barColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricColumn(
                  label: exhausted ? 'Exhausted' : 'Balance',
                  value: Formatters.currency(balance),
                  valueColor:
                      exhausted ? AppColors.danger : AppColors.accent,
                  alignEnd: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
    this.valueColor,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(fontSize: 11.5),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment:
              alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _SalaryBottomSheet extends StatefulWidget {
  const _SalaryBottomSheet({
    required this.monthKey,
    this.initialIncome,
  });

  final String monthKey;
  final MonthIncome? initialIncome;

  @override
  State<_SalaryBottomSheet> createState() => _SalaryBottomSheetState();
}

class _SalaryBottomSheetState extends State<_SalaryBottomSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final MonthIncome? initial = widget.initialIncome;
    _amountController = TextEditingController(
      text:
          initial != null
              ? Formatters.formatIndianGrouping(initial.salary)
              : '',
    );
    _selectedDate = initial?.salaryDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  String? _validateSalary(String? value) {
    final double? amount = Formatters.parseAmount(value ?? '');
    if (amount == null || amount <= 0) {
      return 'Enter a valid salary above ₹0';
    }
    if (amount > 9999999) {
      return 'Maximum amount is ₹99,99,999';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      Haptics.error();
      return;
    }
    final double salary = Formatters.parseAmount(_amountController.text)!;
    context.read<ExpenseProvider>().setSalary(
          monthKey: widget.monthKey,
          salary: salary,
          salaryDate: _selectedDate,
        );
    Navigator.of(context).pop(salary);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bool isEditing = widget.initialIncome != null;

    return SafeArea(
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppLayout.maxContentWidth,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
            child: Form(
              key: _formKey,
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
                  Text(
                    isEditing
                        ? 'Edit salary (${Formatters.monthLabelFromKey(widget.monthKey)})'
                        : 'Add salary (${Formatters.monthLabelFromKey(widget.monthKey)})',
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'All expenses in this month will be deducted from this salary.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _amountController,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: <IndianCurrencyInputFormatter>[
                      IndianCurrencyInputFormatter(),
                    ],
                    validator: _validateSalary,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Salary amount',
                      prefixText: '₹ ',
                      hintText: '50,000',
                    ),
                    onFieldSubmitted: (_) => _save(),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Received on: ${Formatters.friendlyDay(_selectedDate)} (${Formatters.dayMonthYear(_selectedDate)})',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: isEditing ? 'Update salary' : 'Save salary',
                    icon: Icons.check_rounded,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
