import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/day_record.dart';
import '../services/analytics_service.dart';
import 'app_card.dart';

/// Daily spend bar chart with animated 7-day / 30-day window toggle.
class DailySpendBarChart extends StatefulWidget {
  const DailySpendBarChart({
    super.key,
    required this.daysMap,
  });

  final Map<String, DayRecord> daysMap;

  @override
  State<DailySpendBarChart> createState() => _DailySpendBarChartState();
}

class _DailySpendBarChartState extends State<DailySpendBarChart> {
  int _windowDays = 7;

  void _setWindow(int days) {
    if (_windowDays == days) return;
    Haptics.selection();
    setState(() => _windowDays = days);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<DailySpendPoint> points = AnalyticsService.dailySeries(
      widget.daysMap,
      days: _windowDays,
    );

    final double peak = points.fold<double>(
      0.0,
      (double m, DailySpendPoint p) => math.max(m, p.amount),
    );
    final double maxY = peak <= 0 ? 1000.0 : peak * 1.2;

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
                    Text('Daily Spending', style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Last $_windowDays days',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _WindowChip(
                      label: '7D',
                      selected: _windowDays == 7,
                      onTap: () => _setWindow(7),
                    ),
                    _WindowChip(
                      label: '30D',
                      selected: _windowDays == 30,
                      onTap: () => _setWindow(30),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 185,
            child: BarChart(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              BarChartData(
                maxY: maxY,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 3,
                  getDrawingHorizontalLine:
                      (double value) => const FlLine(
                        color: AppColors.divider,
                        strokeWidth: 1,
                      ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.textPrimary,
                    getTooltipItem: (
                      BarChartGroupData group,
                      int groupIndex,
                      BarChartRodData rod,
                      int rodIndex,
                    ) {
                      final DailySpendPoint point = points[group.x];
                      return BarTooltipItem(
                        '${Formatters.friendlyDay(point.date)}\n${Formatters.currency(point.amount)}',
                        const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (double value, TitleMeta meta) {
                        final int idx = value.toInt();
                        if (idx < 0 || idx >= points.length) {
                          return const SizedBox.shrink();
                        }
                        if (_windowDays == 30 &&
                            idx != 0 &&
                            idx != 29 &&
                            idx % 7 != 0) {
                          return const SizedBox.shrink();
                        }
                        final DailySpendPoint pt = points[idx];
                        final String label =
                            _windowDays == 7
                                ? Formatters.shortDayName(pt.date)
                                : '${pt.date.day}';
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            label,
                            style: textTheme.bodySmall?.copyWith(fontSize: 10.5),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List<BarChartGroupData>.generate(points.length, (
                  int index,
                ) {
                  final DailySpendPoint pt = points[index];
                  return BarChartGroupData(
                    x: index,
                    barRods: <BarChartRodData>[
                      BarChartRodData(
                        toY: pt.amount,
                        width: _windowDays == 7 ? 18 : 6,
                        color:
                            pt.amount > 0
                                ? AppColors.primary
                                : AppColors.surfaceMuted,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WindowChip extends StatelessWidget {
  const _WindowChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow:
              selected
                  ? <BoxShadow>[
                    BoxShadow(
                      color: AppColors.textPrimary.withAlpha(15),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                  : null,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected ? AppColors.primary : AppColors.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
