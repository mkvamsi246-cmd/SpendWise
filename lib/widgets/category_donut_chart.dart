import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../services/analytics_service.dart';
import 'app_card.dart';

/// Interactive category donut chart highlighting tapped slices in the center.
class CategoryDonutChart extends StatefulWidget {
  const CategoryDonutChart({
    super.key,
    required this.breakdown,
    required this.title,
    this.subtitle,
  });

  final List<CategoryBreakdown> breakdown;
  final String title;
  final String? subtitle;

  @override
  State<CategoryDonutChart> createState() => _CategoryDonutChartState();
}

class _CategoryDonutChartState extends State<CategoryDonutChart> {
  int _selectedIndex = -1;

  @override
  void didUpdateWidget(covariant CategoryDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex >= widget.breakdown.length) {
      _selectedIndex = -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double total = widget.breakdown.fold<double>(
      0.0,
      (double sum, CategoryBreakdown item) => sum + item.amount,
    );

    final CategoryBreakdown? selected =
        (_selectedIndex >= 0 && _selectedIndex < widget.breakdown.length)
            ? widget.breakdown[_selectedIndex]
            : null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(widget.title, style: textTheme.titleMedium)),
              if (widget.subtitle != null)
                Text(widget.subtitle!, style: textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                PieChart(
                  PieChartData(
                    sectionsSpace: 3,
                    centerSpaceRadius: 56,
                    pieTouchData: PieTouchData(
                      touchCallback: (
                        FlTouchEvent event,
                        PieTouchResponse? response,
                      ) {
                        if (event is! FlTapUpEvent) return;
                        final int? touched =
                            response?.touchedSection?.touchedSectionIndex;
                        if (touched == null || touched < 0) {
                          if (_selectedIndex != -1) {
                            setState(() => _selectedIndex = -1);
                          }
                          return;
                        }
                        Haptics.selection();
                        setState(() {
                          _selectedIndex =
                              _selectedIndex == touched ? -1 : touched;
                        });
                      },
                    ),
                    sections: List<PieChartSectionData>.generate(
                      widget.breakdown.length,
                      (int index) {
                        final CategoryBreakdown item = widget.breakdown[index];
                        final bool isSelected = index == _selectedIndex;
                        return PieChartSectionData(
                          value: item.amount,
                          color: item.category.color,
                          radius: isSelected ? 46 : 38,
                          showTitle: false,
                        );
                      },
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child:
                      selected != null
                          ? Column(
                            key: ValueKey<String>(selected.category.name),
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                selected.category.icon,
                                size: 18,
                                color: selected.category.color,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                Formatters.currency(selected.amount),
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${(selected.percent * 100).round()}% • ${selected.category.label}',
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                  color: selected.category.color,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                          : Column(
                            key: const ValueKey<String>('all'),
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text('Total', style: textTheme.bodySmall),
                              Text(
                                Formatters.currency(total),
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Tap slice',
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List<Widget>.generate(widget.breakdown.length, (int i) {
              final CategoryBreakdown item = widget.breakdown[i];
              final bool active = i == _selectedIndex;
              return GestureDetector(
                onTap: () {
                  Haptics.selection();
                  setState(() => _selectedIndex = active ? -1 : i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        active
                            ? item.category.softColor
                            : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: active ? item.category.color : AppColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: item.category.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${item.category.label} ${(item.percent * 100).round()}%',
                        style: textTheme.labelSmall?.copyWith(
                          color:
                              active
                                  ? item.category.color
                                  : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
