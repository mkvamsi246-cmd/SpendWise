import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/insight.dart';

/// Auto-advancing insight carousel colored by severity.
class InsightsCarousel extends StatefulWidget {
  const InsightsCarousel({
    super.key,
    required this.insights,
    this.autoAdvanceInterval = const Duration(seconds: 5),
  });

  final List<Insight> insights;
  final Duration autoAdvanceInterval;

  @override
  State<InsightsCarousel> createState() => _InsightsCarouselState();
}

class _InsightsCarouselState extends State<InsightsCarousel> {
  late final PageController _pageController;
  Timer? _timer;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant InsightsCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.insights.length != widget.insights.length) {
      if (_activeIndex >= widget.insights.length) {
        _activeIndex = 0;
        if (_pageController.hasClients) {
          _pageController.jumpToPage(0);
        }
      }
      _restartTimer();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    if (widget.insights.length <= 1) return;

    _timer = Timer.periodic(widget.autoAdvanceInterval, (_) {
      if (!mounted || !_pageController.hasClients) return;
      final int next = (_activeIndex + 1) % widget.insights.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  ({Color bg, Color border, Color accent}) _colorsFor(InsightSeverity severity) {
    switch (severity) {
      case InsightSeverity.critical:
        return (
          bg: AppColors.dangerSoft,
          border: AppColors.danger.withAlpha(90),
          accent: AppColors.danger,
        );
      case InsightSeverity.warning:
        return (
          bg: AppColors.warningSoft,
          border: AppColors.warning.withAlpha(95),
          accent: AppColors.warning,
        );
      case InsightSeverity.positive:
        return (
          bg: AppColors.accentSoft,
          border: AppColors.accent.withAlpha(90),
          accent: AppColors.accent,
        );
      case InsightSeverity.info:
        return (
          bg: AppColors.primarySoft,
          border: AppColors.primary.withAlpha(75),
          accent: AppColors.primary,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.insights.isEmpty) {
      return const SizedBox.shrink();
    }

    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      children: <Widget>[
        SizedBox(
          height: 112,
          child: PageView.builder(
            controller: _pageController,
            itemCount: widget.insights.length,
            onPageChanged: (int index) {
              setState(() => _activeIndex = index);
              _restartTimer();
            },
            itemBuilder: (BuildContext context, int index) {
              final Insight insight = widget.insights[index];
              final palette = _colorsFor(insight.severity);

              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.bg,
                  borderRadius: BorderRadius.circular(AppLayout.cardRadius),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(insight.icon, color: palette.accent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            insight.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            insight.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (widget.insights.length > 1) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(widget.insights.length, (int i) {
              final bool active = i == _activeIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: active ? 18 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: active ? AppColors.primary : AppColors.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}
