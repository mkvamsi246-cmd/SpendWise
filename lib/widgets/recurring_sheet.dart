import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/categories.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/payment_mode.dart';
import '../models/recurring_template.dart';
import '../providers/expense_provider.dart';
import 'category_chip.dart';
import 'gradient_button.dart';
import 'payment_mode_chip.dart';

/// Preset recurring template metadata for one-tap filling.
class RecurringPreset {
  const RecurringPreset({
    required this.title,
    required this.category,
    required this.mode,
  });

  final String title;
  final ExpenseCategory category;
  final PaymentMode mode;
}

const List<RecurringPreset> kRecurringPresets = <RecurringPreset>[
  RecurringPreset(
    title: 'Rent',
    category: ExpenseCategory.rent,
    mode: PaymentMode.upi,
  ),
  RecurringPreset(
    title: 'Wi-Fi',
    category: ExpenseCategory.bills,
    mode: PaymentMode.upi,
  ),
  RecurringPreset(
    title: 'Mobile recharge',
    category: ExpenseCategory.recharge,
    mode: PaymentMode.upi,
  ),
  RecurringPreset(
    title: 'Netflix',
    category: ExpenseCategory.entertainment,
    mode: PaymentMode.card,
  ),
  RecurringPreset(
    title: 'Gym',
    category: ExpenseCategory.health,
    mode: PaymentMode.upi,
  ),
  RecurringPreset(
    title: 'Spotify',
    category: ExpenseCategory.entertainment,
    mode: PaymentMode.card,
  ),
];

/// Modal bottom sheet for creating a recurring quick-add expense template.
class RecurringFormSheet extends StatefulWidget {
  const RecurringFormSheet({super.key});

  static Future<RecurringTemplate?> show(BuildContext context) {
    return showModalBottomSheet<RecurringTemplate>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const RecurringFormSheet(),
    );
  }

  @override
  State<RecurringFormSheet> createState() => _RecurringFormSheetState();
}

class _RecurringFormSheetState extends State<RecurringFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  ExpenseCategory _selectedCategory = ExpenseCategory.bills;
  PaymentMode _selectedMode = PaymentMode.upi;

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _applyPreset(RecurringPreset preset) {
    Haptics.selection();
    setState(() {
      _titleController.text = preset.title;
      _selectedCategory = preset.category;
      _selectedMode = preset.mode;
    });
  }

  String? _validateTitle(String? value) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter a template title';
    }
    if (trimmed.length > 30) {
      return 'Title must be 30 characters or fewer';
    }
    return null;
  }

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

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      Haptics.error();
      return;
    }

    final double amount = Formatters.parseAmount(_amountController.text)!;
    final RecurringTemplate? created = context
        .read<ExpenseProvider>()
        .addRecurring(
          title: _titleController.text.trim(),
          category: _selectedCategory,
          amount: amount,
          mode: _selectedMode,
        );

    if (created != null) {
      Haptics.success();
      Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: AppLayout.maxContentWidth,
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: SingleChildScrollView(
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
                  Text('New recurring template', style: textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Pick a preset or enter your own for one-tap Quick Add.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: kRecurringPresets.map((RecurringPreset preset) {
                      final bool active =
                          _titleController.text.trim().toLowerCase() ==
                          preset.title.toLowerCase();
                      return ChoiceChip(
                        label: Text(preset.title),
                        selected: active,
                        selectedColor: AppColors.primarySoft,
                        backgroundColor: AppColors.surfaceSubtle,
                        side: BorderSide(
                          color: active ? AppColors.primary : AppColors.border,
                        ),
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color:
                              active
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => _applyPreset(preset),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    validator: _validateTitle,
                    decoration: const InputDecoration(
                      labelText: 'Title',
                      hintText: 'e.g. Rent, Wi-Fi, Netflix',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: <IndianCurrencyInputFormatter>[
                      IndianCurrencyInputFormatter(),
                    ],
                    validator: _validateAmount,
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      prefixText: '₹ ',
                      hintText: '999',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Category', style: textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ExpenseCategory.values.map((ExpenseCategory cat) {
                      return CategoryChip(
                        category: cat,
                        compact: true,
                        selected: _selectedCategory == cat,
                        onTap: () => setState(() => _selectedCategory = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text('Payment mode', style: textTheme.labelLarge),
                  const SizedBox(height: 8),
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
                  const SizedBox(height: 20),
                  GradientButton(
                    label: 'Save template',
                    icon: Icons.bolt_rounded,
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
