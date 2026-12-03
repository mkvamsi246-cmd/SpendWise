import 'package:flutter/material.dart';

/// Categorization of automatically generated spending insights.
enum InsightType {
  categoryDelta,
  topCategoryShare,
  biggestDay,
  weekendVsWeekday,
  dailyAverageProjection,
  closedStreak,
  positiveTrend,
}

/// Severity priority ordering for sorting and tinting insight cards.
enum InsightSeverity {
  critical(priority: 0),
  warning(priority: 1),
  positive(priority: 2),
  info(priority: 3);

  const InsightSeverity({required this.priority});

  final int priority;
}

/// Actionable personal-finance insight displayed in [InsightsCarousel].
class Insight {
  const Insight({
    required this.type,
    required this.icon,
    required this.title,
    required this.message,
    required this.severity,
  });

  final InsightType type;
  final IconData icon;
  final String title;
  final String message;
  final InsightSeverity severity;
}
