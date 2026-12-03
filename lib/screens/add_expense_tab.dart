import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/categories.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/day_record.dart';
import '../models/expense.dart';
import '../models/payment_mode.dart';
import '../models/recurring_template.dart';
import '../providers/expense_provider.dart';
import '../services/toast_service.dart';
import '../widgets/animated_counter.dart';
import '../widgets/app_card.dart';
import '../widgets/days_list.dart';
import '../widgets/empty_state.dart';
import '../widgets/flying_coin_overlay.dart';
import '../widgets/gradient_button.dart';
import '../widgets/payment_mode_chip.dart';
import '../widgets/salary_card.dart';

/// Fast daily expense entry screen with date strip, quick-add recurring, and locked-day support.
class AddExpenseTab extends StatefulWidget {
  const AddExpenseTab({
    super.key,
    this.onFirstSalaryAdded,
  });

  final VoidCallback? onFirstSalaryAdded;

  @override
  State<AddExpenseTab> createState() => _AddExpenseTabState();
}

class _AddExpenseTabState extends State<AddExpenseTab>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final ScrollController _dateScrollController = ScrollController();
  final GlobalKey _addedHeaderKey = GlobalKey();

  late final List<DateTime> _stripDates;
  late DateTime _selectedDate;
  ExpenseCategory _selectedCategory = ExpenseCategory.food;
  PaymentMode _selectedMode = PaymentMode.upi;

  late final AnimationController _checkPopController;
  Timer? _checkPopTimer;
  bool _showCheckPop = false;

  @override
  void initState() {
    super.initState();
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    _stripDates = List<DateTime>.generate(
      15,
      (int index) => today.subtract(Duration(days: 14 - index)),
    );
    _selectedDate = today;

    _checkPopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_dateScrollController.hasClients) {
        _dateScrollController.jumpTo(
          _dateScrollController.position.maxScrollExtent,
        );
      }
    });
  }

  @override
  void dispose() {
    _checkPopTimer?.cancel();
    _amountController.dispose();
    _dateScrollController.dispose();
    _checkPopController.dispose();
    super.dispose();
  }

  String get _selectedDateKey => Formatters.dayKey(_selectedDate);
  String get _selectedMonthKey => Formatters.monthKey(_selectedDate);

  String? _validateAmount(String? value) {
    final double? amount = Formatters.parseAmount(value ?? '');
    if (amount == null || amount <= 0) {
      return 'Enter an amount above ₹0';
    }
    if (amount > 9999999) {
      return 'Maximum amount is ₹99,99,999';
    }
    return null;
  }

  DateTime _entryTimestampForSelectedDate() {
    final DateTime now = DateTime.now();
    return DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      now.hour,
      now.minute,
      now.second,
      now.millisecond,
    );
  }

  void _triggerCheckPop() {
    _checkPopTimer?.cancel();
    setState(() => _showCheckPop = true);
    _checkPopController.forward(from: 0).then((_) {
      _checkPopTimer?.cancel();
      _checkPopTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) {
          setState(() => _showCheckPop = false);
        }
      });
    });
  }

  void _submitExpense() {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    if (provider.isDayClosed(_selectedDateKey)) {
      Haptics.error();
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      Haptics.error();
      return;
    }

    final double amount = Formatters.parseAmount(_amountController.text)!;
    final String dateKey = _selectedDateKey;
    final Expense? added = provider.addExpense(
      category: _selectedCategory,
      amount: amount,
      mode: _selectedMode,
      dateKey: dateKey,
      time: _entryTimestampForSelectedDate(),
    );

    if (added == null) return;

    _amountController.clear();
    FocusScope.of(context).unfocus();
    Haptics.success();
    _triggerCheckPop();

    ToastService.show(
      context,
      message:
          'Added ${added.category.label} (${Formatters.currency(added.amount)})',
      onUndo: () => provider.deleteExpense(dateKey, added.id),
    );
  }

  Future<void> _handleQuickAdd(
    RecurringTemplate template,
    GlobalKey cardKey,
  ) async {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    if (provider.isDayClosed(_selectedDateKey)) {
      Haptics.error();
      return;
    }

    final bool alreadyThisMonth = provider.isTemplateAddedInMonth(
      template.id,
      _selectedMonthKey,
    );

    if (alreadyThisMonth) {
      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: const Text('Added this month'),
            content: Text(
              '"${template.title}" (${Formatters.currency(template.amount)}) was already added this month. Add it again to ${Formatters.friendlyDay(_selectedDate)}?',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Add again'),
              ),
            ],
          );
        },
      );
      if (confirm != true || !mounted) return;
    }

    _launchCoinFromCard(cardKey, template.category.color);

    final String dateKey = _selectedDateKey;
    final Expense? added = provider.addExpense(
      category: template.category,
      amount: template.amount,
      mode: template.mode,
      dateKey: dateKey,
      time: _entryTimestampForSelectedDate(),
      templateId: template.id,
    );

    if (added == null || !mounted) return;

    Haptics.success();
    _triggerCheckPop();
    ToastService.show(
      context,
      message:
          'Quick added ${template.title} (${Formatters.currency(template.amount)})',
      onUndo: () => provider.deleteExpense(dateKey, added.id),
    );
  }

  void _launchCoinFromCard(GlobalKey cardKey, Color color) {
    final RenderBox? startBox =
        cardKey.currentContext?.findRenderObject() as RenderBox?;
    final RenderBox? endBox =
        _addedHeaderKey.currentContext?.findRenderObject() as RenderBox?;
    if (startBox == null || endBox == null) return;

    final Offset startCenter =
        startBox.localToGlobal(startBox.size.center(Offset.zero));
    final Offset endCenter =
        endBox.localToGlobal(endBox.size.center(Offset.zero));

    FlyingCoinOverlay.launch(
      context,
      startGlobal: startCenter,
      endGlobal: endCenter,
      color: color,
    );
  }

  void _deleteExpenseWithUndo(Expense expense) {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    final String dateKey = _selectedDateKey;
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

    final String dateKey = _selectedDateKey;
    final String monthKey = _selectedMonthKey;
    final DayRecord dayRecord = provider.dayRecord(dateKey);
    final bool isClosed = dayRecord.closed;
    final List<Expense> dayExpenses = dayRecord.expenses.reversed.toList();
    final List<RecurringTemplate> templates = provider.recurringTemplates;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: <Widget>[
        // Horizontal 14-day + today date strip
        SizedBox(
          height: 76,
          child: ListView.separated(
            controller: _dateScrollController,
            scrollDirection: Axis.horizontal,
            itemCount: _stripDates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (BuildContext context, int index) {
              final DateTime date = _stripDates[index];
              final String key = Formatters.dayKey(date);
              final bool selected = key == dateKey;
              final DayRecord record = provider.dayRecord(key);
              final bool hasItems = record.expenses.isNotEmpty;

              return GestureDetector(
                onTap: () {
                  Haptics.selection();
                  setState(() => _selectedDate = date);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: 56,
                  decoration: BoxDecoration(
                    gradient: selected ? AppColors.primaryGradient : null,
                    color: selected ? null : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color:
                          selected
                              ? Colors.transparent
                              : (record.closed
                                  ? AppColors.accent.withAlpha(110)
                                  : AppColors.border),
                    ),
                    boxShadow:
                        selected
                            ? <BoxShadow>[
                              BoxShadow(
                                color: AppColors.primary.withAlpha(65),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ]
                            : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        Formatters.shortDayName(date),
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                          color:
                              selected
                                  ? Colors.white.withAlpha(220)
                                  : AppColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${date.day}',
                        style: textTheme.titleMedium?.copyWith(
                          color:
                              selected ? Colors.white : AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (record.closed)
                        Icon(
                          Icons.lock_rounded,
                          size: 11,
                          color: selected ? Colors.white : AppColors.accent,
                        )
                      else
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: hasItems ? 6 : 0,
                          height: 6,
                          decoration: BoxDecoration(
                            color: selected ? Colors.white : AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Salary Card for selected date's month
        SalaryCard(
          monthKey: monthKey,
          onFirstSalaryAdded: widget.onFirstSalaryAdded,
        ),
        const SizedBox(height: 14),

        // Closed-day lock banner
        if (isClosed) ...<Widget>[
          AppCard(
            color: AppColors.warningSoft,
            borderColor: AppColors.warning.withAlpha(110),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: <Widget>[
                const Icon(Icons.lock_rounded, color: AppColors.warning),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${Formatters.friendlyDay(_selectedDate)} is closed',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Reopen this day to add or delete expenses.',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed:
                      () => DayActions.reopenDayFlow(context, dateKey),
                  child: const Text('Reopen'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Quick Add horizontal recurring row
        if (templates.isNotEmpty) ...<Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Quick add', style: textTheme.titleSmall),
              Text(
                '1-tap to ${Formatters.friendlyDay(_selectedDate)}',
                style: textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          IgnorePointer(
            ignoring: isClosed,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: isClosed ? 0.45 : 1.0,
              child: SizedBox(
                height: 116,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: templates.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (BuildContext context, int index) {
                    final RecurringTemplate template = templates[index];
                    final bool addedThisMonth = provider.isTemplateAddedInMonth(
                      template.id,
                      monthKey,
                    );
                    final GlobalKey cardKey = GlobalKey();

                    return SizedBox(
                      width: 158,
                      child: AppCard(
                        key: cardKey,
                        padding: const EdgeInsets.all(12),
                        onTap: () => _handleQuickAdd(template, cardKey),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: template.category.softColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    template.category.icon,
                                    size: 16,
                                    color: template.category.color,
                                  ),
                                ),
                                const Spacer(),
                                if (addedThisMonth)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentSoft,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Added this month',
                                      style: textTheme.labelSmall?.copyWith(
                                        fontSize: 9.5,
                                        color: AppColors.accent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              template.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Text(
                                  Formatters.currency(template.amount),
                                  style: textTheme.titleSmall?.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  template.mode.label,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Expense Entry Form (Amount is the only typed input)
        IgnorePointer(
          ignoring: isClosed,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: isClosed ? 0.45 : 1.0,
            child: AppCard(
              padding: const EdgeInsets.all(18),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Add expense',
                            style: textTheme.titleMedium,
                          ),
                        ),
                        if (_showCheckPop)
                          ScaleTransition(
                            scale: CurvedAnimation(
                              parent: _checkPopController,
                              curve: Curves.elasticOut,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 16,
                                    color: AppColors.accent,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Saved',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _amountController,
                      enabled: !isClosed,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.done,
                      inputFormatters: <IndianCurrencyInputFormatter>[
                        IndianCurrencyInputFormatter(),
                      ],
                      validator: _validateAmount,
                      onFieldSubmitted: (_) => _submitExpense(),
                      style: textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        hintText: '0',
                        prefixText: '₹ ',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Category', style: textTheme.labelLarge),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: ExpenseCategory.values.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 1.32,
                          ),
                      itemBuilder: (BuildContext context, int index) {
                        final ExpenseCategory cat =
                            ExpenseCategory.values[index];
                        return _LargeCategoryChip(
                          category: cat,
                          selected: _selectedCategory == cat,
                          onTap: () {
                            Haptics.selection();
                            setState(() => _selectedCategory = cat);
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Text('Payment mode', style: textTheme.labelLarge),
                    const SizedBox(height: 10),
                    Row(
                      children: PaymentMode.values.map((PaymentMode mode) {
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: mode == PaymentMode.card ? 0 : 8,
                            ),
                            child: PaymentModeChip(
                              mode: mode,
                              selected: _selectedMode == mode,
                              onTap: () => setState(() => _selectedMode = mode),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    GradientButton(
                      label: 'Add expense',
                      icon: Icons.add_rounded,
                      onPressed: isClosed ? null : _submitExpense,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Added on <date> header + Close/Reopen button
        Row(
          key: _addedHeaderKey,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Added on ${Formatters.friendlyDay(_selectedDate)}',
                    style: textTheme.titleMedium,
                  ),
                  AnimatedCounter(
                    value: dayRecord.totalSpent,
                    prefix: 'Total: ',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (isClosed)
              OutlinedButton.icon(
                onPressed: () => DayActions.reopenDayFlow(context, dateKey),
                icon: const Icon(Icons.lock_open_rounded, size: 17),
                label: const Text('Reopen day'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              )
            else
              FilledButton.tonalIcon(
                onPressed: () => DayActions.closeDayFlow(context, dateKey),
                icon: const Icon(Icons.lock_outline_rounded, size: 17),
                label: const Text('Close day'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primarySoft,
                  foregroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        if (dayExpenses.isEmpty)
          const EmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'No expenses on this day',
            subtitle: 'Enter an amount above or tap Quick add to record one.',
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: dayExpenses.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              final Expense expense = dayExpenses[index];
              return Dismissible(
                key: ValueKey<String>(expense.id),
                direction:
                    isClosed
                        ? DismissDirection.none
                        : DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(AppLayout.cardRadius),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.danger,
                  ),
                ),
                onDismissed: (_) => _deleteExpenseWithUndo(expense),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: expense.category.softColor,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          expense.category.icon,
                          color: expense.category.color,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              expense.category.label,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${expense.mode.label} • ${Formatters.time(expense.time)}',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        Formatters.currency(expense.amount),
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _LargeCategoryChip extends StatefulWidget {
  const _LargeCategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final ExpenseCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_LargeCategoryChip> createState() => _LargeCategoryChipState();
}

class _LargeCategoryChipState extends State<_LargeCategoryChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceController;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.0, end: 1.09),
        weight: 45,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.09, end: 0.96),
        weight: 30,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.96, end: 1.0),
        weight: 25,
      ),
    ]).animate(_bounceController);
  }

  @override
  void didUpdateWidget(covariant _LargeCategoryChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.selected && widget.selected) {
      _bounceController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color catColor = widget.category.color;
    final BorderRadius radius = BorderRadius.circular(16);

    return ScaleTransition(
      scale: _scale,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color:
                  widget.selected
                      ? widget.category.softColor
                      : AppColors.surfaceSubtle,
              borderRadius: radius,
              border: Border.all(
                color: widget.selected ? catColor : AppColors.border,
                width: widget.selected ? 1.6 : 1.0,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  widget.category.icon,
                  size: 22,
                  color: widget.selected ? catColor : AppColors.textSecondary,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight:
                        widget.selected ? FontWeight.w600 : FontWeight.w500,
                    color: widget.selected ? catColor : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
