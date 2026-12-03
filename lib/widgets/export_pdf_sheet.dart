import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/month_summary.dart';
import '../providers/expense_provider.dart';
import '../services/pdf_export_service.dart';
import 'app_card.dart';
import 'gradient_button.dart';

/// Bottom sheet allowing range-constrained PDF export across months with data.
class ExportPdfSheet extends StatefulWidget {
  const ExportPdfSheet({
    super.key,
    required this.summaries,
  });

  final List<MonthSummary> summaries;

  static Future<void> show(
    BuildContext context,
    List<MonthSummary> summaries,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ExportPdfSheet(summaries: summaries),
    );
  }

  @override
  State<ExportPdfSheet> createState() => _ExportPdfSheetState();
}

class _ExportPdfSheetState extends State<ExportPdfSheet> {
  late final List<String> _chronologicalKeys;
  late String _fromMonthKey;
  late String _toMonthKey;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _chronologicalKeys = widget.summaries
        .map((MonthSummary s) => s.monthKey)
        .toList()
      ..sort();
    _fromMonthKey = _chronologicalKeys.first;
    _toMonthKey = _chronologicalKeys.last;
  }

  Future<void> _export() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    Haptics.light();

    try {
      final ExpenseProvider provider = context.read<ExpenseProvider>();
      final Uint8List bytes = await PdfExportService.buildPdf(
        userName: provider.currentUserName,
        fromMonthKey: _fromMonthKey,
        toMonthKey: _toMonthKey,
        daysMap: provider.daysMap,
        monthsMap: provider.monthsMap,
      );

      if (!mounted) return;
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'spendwise_${_fromMonthKey}_to_$_toMonthKey.pdf',
      );
      if (mounted) {
        Haptics.success();
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    double previewSpent = 0.0;
    double previewReceived = 0.0;
    for (final MonthSummary s in widget.summaries) {
      if (s.monthKey.compareTo(_fromMonthKey) >= 0 &&
          s.monthKey.compareTo(_toMonthKey) <= 0) {
        previewSpent += s.spent;
        previewReceived += s.salary ?? 0.0;
      }
    }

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
                Text('Export PDF report', style: textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Select a month range with recorded activity.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _fromMonthKey,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'From month',
                        ),
                        items: _chronologicalKeys.map((String key) {
                          return DropdownMenuItem<String>(
                            value: key,
                            child: Text(
                              Formatters.monthLabelFromKey(key),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged:
                            _isExporting
                                ? null
                                : (String? value) {
                                  if (value == null) return;
                                  setState(() {
                                    _fromMonthKey = value;
                                    if (_fromMonthKey.compareTo(_toMonthKey) >
                                        0) {
                                      _toMonthKey = _fromMonthKey;
                                    }
                                  });
                                },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey<String>('to_$_toMonthKey'),
                        initialValue: _toMonthKey,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'To month',
                        ),
                        items: _chronologicalKeys
                            .where(
                              (String key) =>
                                  key.compareTo(_fromMonthKey) >= 0,
                            )
                            .map((String key) {
                              return DropdownMenuItem<String>(
                                value: key,
                                child: Text(
                                  Formatters.monthLabelFromKey(key),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            })
                            .toList(),
                        onChanged:
                            _isExporting
                                ? null
                                : (String? value) {
                                  if (value == null) return;
                                  setState(() => _toMonthKey = value);
                                },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppCard(
                  color: AppColors.surfaceSubtle,
                  enableShadow: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Spent: ${Formatters.currency(previewSpent)}',
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Received: ${Formatters.currency(previewReceived)}',
                          textAlign: TextAlign.end,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                GradientButton(
                  label: _isExporting ? 'Generating PDF...' : 'Share / Save PDF',
                  icon: Icons.picture_as_pdf_rounded,
                  isLoading: _isExporting,
                  onPressed: _export,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
