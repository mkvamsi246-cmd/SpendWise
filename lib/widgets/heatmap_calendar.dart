import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/day_record.dart';
import '../services/analytics_service.dart';
import 'app_card.dart';
import 'days_list.dart';

/// Five heatmap intensity colors from near-white (level 0) to deep indigo (level 4).
const List<Color> kHeatmapPalette = <Color>[
  Color(0xFFF8FAFC), // 0: no spend
  Color(0xFFE0E7FF), // 1: low
  Color(0xFFA5B4FC), // 2: moderate
  Color(0xFF6366F1), // 3: high
  Color(0xFF4F46E5), // 4: peak
];

/// Custom Monday-to-Sunday monthly spend heatmap with staggered scale & slide transitions.
class HeatmapCalendar extends StatefulWidget {
  const HeatmapCalendar({
    super.key,
    required this.daysMap,
    this.initialMonth,
    this.onDayTap,
  });

  final Map<String, DayRecord> daysMap;
  final DateTime? initialMonth;
  final ValueChanged<String>? onDayTap;

  @override
  State<HeatmapCalendar> createState() => _HeatmapCalendarState();
}

class _HeatmapCalendarState extends State<HeatmapCalendar> {
  static const List<String> _weekdayHeaders = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  late DateTime _displayedMonth;
  int _slideDirection = 1;
  int _animationEpoch = 0;

  @override
  void initState() {
    super.initState();
    final DateTime base = widget.initialMonth ?? DateTime.now();
    _displayedMonth = DateTime(base.year, base.month, 1);
  }

  @override
  void didUpdateWidget(covariant HeatmapCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialMonth != null &&
        (oldWidget.initialMonth == null ||
            oldWidget.initialMonth!.year != widget.initialMonth!.year ||
            oldWidget.initialMonth!.month != widget.initialMonth!.month)) {
      _displayedMonth = DateTime(
        widget.initialMonth!.year,
        widget.initialMonth!.month,
        1,
      );
      _animationEpoch++;
    }
  }

  void _changeMonth(int delta) {
    Haptics.selection();
    setState(() {
      _slideDirection = delta >= 0 ? 1 : -1;
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
      _animationEpoch++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String monthKey = Formatters.monthKey(_displayedMonth);
    final double maxDayAmount = AnalyticsService.maxDaySpentInMonth(
      widget.daysMap,
      monthKey,
    );

    final int daysInMonth = DateUtils.getDaysInMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
    // DateTime.weekday: Monday = 1 .. Sunday = 7 -> leading blanks 0..6
    final int leadingEmpty = _displayedMonth.weekday - 1;
    final int totalSlots = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Monthly Heatmap', style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      Formatters.monthLabel(_displayedMonth),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Previous month',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                tooltip: 'Next month',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Monday to Sunday header row
          Row(
            children: _weekdayHeaders
                .map(
                  (String label) => Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (Widget child, Animation<double> animation) {
              final Offset begin = Offset(0.18 * _slideDirection, 0);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: begin,
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: GridView.builder(
              key: ValueKey<String>('$monthKey-$_animationEpoch'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: totalSlots,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1,
              ),
              itemBuilder: (BuildContext context, int slotIndex) {
                final int dayNum = slotIndex - leadingEmpty + 1;
                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const SizedBox.shrink();
                }

                final DateTime cellDate = DateTime(
                  _displayedMonth.year,
                  _displayedMonth.month,
                  dayNum,
                );
                final String dateKey = Formatters.dayKey(cellDate);
                final DayRecord? record = widget.daysMap[dateKey];
                final double amount = record?.totalSpent ?? 0.0;
                final bool closed = record?.closed ?? false;
                final int level = AnalyticsService.heatmapIntensityLevel(
                  amount,
                  maxDayAmount,
                );

                return _HeatmapCell(
                  cellKey: Key('heatmap_cell_$dateKey'),
                  dayNumber: dayNum,
                  dateKey: dateKey,
                  date: cellDate,
                  amount: amount,
                  closed: closed,
                  level: level,
                  staggerIndex: dayNum - 1,
                  onTap: () {
                    Haptics.light();
                    if (widget.onDayTap != null) {
                      widget.onDayTap!(dateKey);
                    } else {
                      DayActions.openDayDetailSheet(context, dateKey);
                    }
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // Legend
          Row(
            children: <Widget>[
              Text('Less', style: textTheme.bodySmall?.copyWith(fontSize: 11)),
              const SizedBox(width: 6),
              ...List<Widget>.generate(kHeatmapPalette.length, (int idx) {
                return Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: kHeatmapPalette[idx],
                    borderRadius: BorderRadius.circular(4),
                    border:
                        idx == 0
                            ? Border.all(color: AppColors.border, width: 0.8)
                            : null,
                  ),
                );
              }),
              const SizedBox(width: 4),
              Text('More', style: textTheme.bodySmall?.copyWith(fontSize: 11)),
              const Spacer(),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'Closed',
                style: textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeatmapCell extends StatefulWidget {
  const _HeatmapCell({
    required this.cellKey,
    required this.dayNumber,
    required this.dateKey,
    required this.date,
    required this.amount,
    required this.closed,
    required this.level,
    required this.staggerIndex,
    required this.onTap,
  });

  final Key cellKey;
  final int dayNumber;
  final String dateKey;
  final DateTime date;
  final double amount;
  final bool closed;
  final int level;
  final int staggerIndex;
  final VoidCallback onTap;

  @override
  State<_HeatmapCell> createState() => _HeatmapCellState();
}

class _HeatmapCellState extends State<_HeatmapCell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleController;
  late final Animation<double> _scale;
  Timer? _staggerTimer;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _scale = CurvedAnimation(
      parent: _scaleController,
      curve: Curves.easeOutBack,
    );

    final int delayMs = (widget.staggerIndex * 10).clamp(0, 280);
    _staggerTimer = Timer(Duration(milliseconds: delayMs), () {
      if (mounted) {
        _scaleController.forward();
      }
    });
  }

  @override
  void dispose() {
    _staggerTimer?.cancel();
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color fill = kHeatmapPalette[widget.level];
    final bool darkFill = widget.level >= 3;
    final String tooltipText =
        '${Formatters.dayMonthYear(widget.date)}: ${Formatters.currency(widget.amount)}'
        '${widget.closed ? ' (Closed)' : ''}';

    return ScaleTransition(
      scale: _scale,
      child: Tooltip(
        message: tooltipText,
        triggerMode: TooltipTriggerMode.longPress,
        preferBelow: false,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: widget.onTap,
          child: Container(
            key: widget.cellKey,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(10),
              border:
                  widget.level == 0
                      ? Border.all(color: AppColors.border, width: 0.9)
                      : null,
            ),
            child: Stack(
              children: <Widget>[
                Center(
                  child: Text(
                    '${widget.dayNumber}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight:
                          widget.level > 0 ? FontWeight.w600 : FontWeight.w500,
                      color: darkFill ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
                if (widget.closed)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      key: Key('heatmap_lock_${widget.dateKey}'),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: darkFill ? Colors.white : AppColors.accent,
                        shape: BoxShape.circle,
                      ),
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
