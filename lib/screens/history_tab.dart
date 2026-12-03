import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/haptics.dart';
import '../models/month_summary.dart';
import '../providers/expense_provider.dart';
import '../services/analytics_service.dart';
import '../widgets/empty_state.dart';
import '../widgets/export_pdf_sheet.dart';
import '../widgets/fade_slide_page_route.dart';
import 'month_detail_screen.dart';

/// Level 1 History tab: Month Year cards, year filter chips, Hero drill-down, and PDF export.
class HistoryTab extends StatefulWidget {
  const HistoryTab({
    super.key,
    required this.onOpenAdd,
  });

  final VoidCallback onOpenAdd;

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  int? _selectedYear;

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<MonthSummary> allSummaries = AnalyticsService.buildMonthSummaries(
      provider.daysMap,
      provider.monthsMap,
    );

    if (allSummaries.isEmpty) {
      return EmptyState(
        icon: Icons.calendar_month_rounded,
        title: 'No spending history yet',
        subtitle:
            'Monthly summaries, salary comparisons, and day-by-day breakdowns will appear here.',
        actionLabel: 'Log first expense',
        onAction: widget.onOpenAdd,
      );
    }

    final List<int> years = AnalyticsService.availableYears(allSummaries);
    final int? effectiveYear =
        (_selectedYear != null && years.contains(_selectedYear))
            ? _selectedYear
            : null;

    final List<MonthSummary> filtered =
        effectiveYear == null
            ? allSummaries
            : allSummaries
                .where((MonthSummary s) => s.year == effectiveYear)
                .toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Monthly History', style: textTheme.titleMedium),
              FilledButton.tonalIcon(
                onPressed: () {
                  Haptics.light();
                  ExportPdfSheet.show(context, allSummaries);
                },
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                label: const Text('Export PDF'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primarySoft,
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (years.isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: effectiveYear == null,
                    selectedColor: AppColors.primarySoft,
                    backgroundColor: AppColors.surfaceSubtle,
                    side: BorderSide(
                      color:
                          effectiveYear == null
                              ? AppColors.primary
                              : AppColors.border,
                    ),
                    onSelected: (_) {
                      Haptics.selection();
                      setState(() => _selectedYear = null);
                    },
                  ),
                ),
                ...years.map((int year) {
                  final bool selected = effectiveYear == year;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('$year'),
                      selected: selected,
                      selectedColor: AppColors.primarySoft,
                      backgroundColor: AppColors.surfaceSubtle,
                      side: BorderSide(
                        color: selected ? AppColors.primary : AppColors.border,
                      ),
                      onSelected: (_) {
                        Haptics.selection();
                        setState(() => _selectedYear = year);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: AppLayout.screenPadding,
            itemCount: filtered.length,
            itemBuilder: (BuildContext context, int index) {
              final MonthSummary summary = filtered[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Hero(
                  tag: 'month_hero_${summary.monthKey}',
                  child: Material(
                    color: Colors.transparent,
                    child: MonthSummaryCardContent(
                      summary: summary,
                      onTap: () {
                        Navigator.of(context).push(
                          FadeSlidePageRoute<void>(
                            builder:
                                (_) => MonthDetailScreen(
                                  monthKey: summary.monthKey,
                                ),
                          ),
                        );
                      },
                    ),
                  ),
                )
                    .animate()
                    .fadeIn(
                      delay: Duration(milliseconds: (index * 45).clamp(0, 220)),
                      duration: 260.ms,
                    )
                    .slideY(begin: 0.04, end: 0, duration: 260.ms),
              );
            },
          ),
        ),
      ],
    );
  }
}
