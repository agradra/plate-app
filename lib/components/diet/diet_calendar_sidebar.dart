import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/daily_record.dart';
import '../../models/diet_settings.dart';
import '../../state/diet_log_controller.dart';
import '../../state/diet_settings_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_ui_primitives.dart';
import 'diet_progress_header.dart';

/// 좌측 사이드 팝업 내부에 렌더링되는 세로 스크롤형 식단 달력 막대 그래프
/// - 가장 아래가 오늘(index 0), 위로 스크롤할수록 과거 날짜
/// - 항목을 탭하면 스크롤 고정 없이 즉시 선택 상태와 식단 화면 갱신
/// - 팝업 진입 시 오늘은 하단, 과거 선택 날짜는 최대 세로 중앙에 배치
/// - 오른쪽: `InsetSegmentedBar` 기반 목표 범위 바 + 달성률(%)
/// - 과거 기록이 있는 사이의 빈 날짜는 선택 불가 `X` 행으로 표시
class DietCalendarSidebar extends StatefulWidget {
  const DietCalendarSidebar({
    super.key,
    required this.logController,
    required this.settingsController,
  });

  final DietLogController logController;
  final DietSettingsController settingsController;

  static const double rowHeight = 48.0;

  @override
  State<DietCalendarSidebar> createState() => _DietCalendarSidebarState();
}

class _DietCalendarSidebarState extends State<DietCalendarSidebar> {
  static const double _rowHorizontalPad = 12.0;
  static const double _dateColumnWidth = 68.0;
  static const double _dateToBarGap = 8.0;
  static const double _barToPercentGap = 8.0;
  static const double _percentColumnWidth = 38.0;
  static const List<String> _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  late final ScrollController _scrollController;
  late Listenable _combinedListenable;

  List<String> _cachedDates = const [];
  int _selectedIndex = 0;
  double? _lastViewportHeight;
  bool _didInitialScroll = false;

  double _centerBottom(double viewportHeight) =>
      math.max(0.0, (viewportHeight - DietCalendarSidebar.rowHeight) / 2);

  double _targetScrollOffset(int index, double viewportHeight) {
    final ideal =
        index * DietCalendarSidebar.rowHeight - _centerBottom(viewportHeight);
    if (!_scrollController.hasClients) {
      return math.max(0.0, ideal);
    }
    return ideal.clamp(0.0, _scrollController.position.maxScrollExtent);
  }

  void _jumpToSelectedIfReady(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_scrollController.hasClients ||
          _lastViewportHeight == null) {
        return;
      }
      final target = _targetScrollOffset(index, _lastViewportHeight!);
      if ((_scrollController.offset - target).abs() > 0.5) {
        _scrollController.jumpTo(target);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final settings = widget.settingsController.settings;
    final todayStr = settings.resolveLogicalDate(DateTime.now());

    _cachedDates = _buildVisibleDates(settings, todayStr);
    final selectedIdx = _cachedDates.indexOf(widget.logController.selectedDate);
    _selectedIndex = selectedIdx >= 0 ? selectedIdx : 0;

    _scrollController = ScrollController();
    _combinedListenable = Listenable.merge([
      widget.logController,
      widget.settingsController,
    ]);

    _loadAllSummaries();
  }

  @override
  void didUpdateWidget(covariant DietCalendarSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.logController != widget.logController ||
        oldWidget.settingsController != widget.settingsController) {
      _combinedListenable = Listenable.merge([
        widget.logController,
        widget.settingsController,
      ]);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  static String _formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  List<String> _buildVisibleDates(
    DietSettings fallbackSettings,
    String todayStr,
  ) {
    final anchorDates = <String>{todayStr};
    for (final entry in widget.logController.dailySummaries.entries) {
      if (entry.value.mealCount > 0 && entry.key.compareTo(todayStr) <= 0) {
        anchorDates.add(entry.key);
      }
    }
    final currentSelected = widget.logController.selectedDate;
    if (currentSelected.compareTo(todayStr) <= 0) {
      anchorDates.add(currentSelected);
    }

    var oldestStr = todayStr;
    for (final d in anchorDates) {
      if (d.compareTo(oldestStr) < 0) {
        oldestStr = d;
      }
    }

    final today = _parseDate(todayStr);
    final oldest = _parseDate(oldestStr);
    final result = <String>[];
    for (var i = 0; ; i++) {
      final date = DateTime(today.year, today.month, today.day - i);
      final key = _formatDateKey(date);
      result.add(key);
      if (date.year == oldest.year &&
          date.month == oldest.month &&
          date.day == oldest.day) {
        break;
      }
    }
    return result;
  }

  Future<void> _loadAllSummaries() async {
    final settings = widget.settingsController.settings;
    final todayStr = settings.resolveLogicalDate(DateTime.now());
    await widget.logController.loadCalendarSummaries(
      endDate: todayStr,
      fallbackSettings: settings,
    );
    if (!mounted) return;
    final latestSettings = widget.settingsController.settings;
    final latestToday = latestSettings.resolveLogicalDate(DateTime.now());
    final updated = _buildVisibleDates(latestSettings, latestToday);
    final idx = updated.indexOf(widget.logController.selectedDate);
    _cachedDates = updated;
    _selectedIndex = idx >= 0 ? idx : 0;
    _jumpToSelectedIfReady(_selectedIndex);
  }

  static DateTime _parseDate(String dateStr) {
    final parts = dateStr.split('-');
    if (parts.length != 3) {
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day);
    }
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = int.tryParse(parts[1]) ?? DateTime.now().month;
    final d = int.tryParse(parts[2]) ?? DateTime.now().day;
    return DateTime(y, m, d);
  }

  void _selectIndex(int index) {
    if (_cachedDates.isEmpty) return;
    final clamped = index.clamp(0, _cachedDates.length - 1);
    final dateStr = _cachedDates[clamped];
    final settings = widget.settingsController.settings;

    setState(() {
      _selectedIndex = clamped;
    });
    if (widget.logController.selectedDate != dateStr) {
      widget.logController.loadDate(dateStr, settings);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _combinedListenable,
      builder: (context, _) {
        final fallbackSettings = widget.settingsController.settings;
        final todayStr = fallbackSettings.resolveLogicalDate(DateTime.now());
        final logicalToday = _parseDate(todayStr);
        final visibleDates = _buildVisibleDates(fallbackSettings, todayStr);
        _cachedDates = visibleDates;
        final controllerIdx = visibleDates.indexOf(
          widget.logController.selectedDate,
        );
        final activeIndex = visibleDates.isEmpty
            ? -1
            : (controllerIdx >= 0
                ? controllerIdx
                : _selectedIndex.clamp(0, visibleDates.length - 1));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 세로 스크롤 막대 그래프 본문 (아래=오늘, 위로 갈수록 과거 날짜)
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _lastViewportHeight = constraints.maxHeight;
                  if (!_didInitialScroll) {
                    _didInitialScroll = true;
                    if (activeIndex >= 0) {
                      _jumpToSelectedIfReady(activeIndex);
                    }
                  }
                  final topPadding = math.max(
                    AppSpacing.sm,
                    _centerBottom(constraints.maxHeight),
                  );

                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // 0층: 선택 날짜를 따라 부드럽게 이동하는 단일 하이라이트 사각형
                      if (activeIndex >= 0)
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: activeIndex.toDouble()),
                          duration: AppMotion.normal,
                          curve: AppMotion.standardCurve,
                          builder: (context, animatedIndex, _) {
                            return AnimatedBuilder(
                              animation: _scrollController,
                              builder: (context, _) {
                                final scrollOffset = _scrollController.hasClients
                                    ? _scrollController.offset
                                    : _targetScrollOffset(
                                        activeIndex,
                                        constraints.maxHeight,
                                      );
                                final bottom = animatedIndex *
                                        DietCalendarSidebar.rowHeight -
                                    scrollOffset;
                                return Positioned(
                                  left: AppSpacing.xs2,
                                  right: AppSpacing.xs2,
                                  bottom: bottom,
                                  height: DietCalendarSidebar.rowHeight,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      key: const Key('calendar_active_slot'),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceElevated,
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusSm,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ListView.builder(
                        key: const Key('calendar_bar_list'),
                        controller: _scrollController,
                        reverse: true,
                        physics: const ClampingScrollPhysics(),
                        padding: EdgeInsets.only(top: topPadding),
                        itemExtent: DietCalendarSidebar.rowHeight,
                        itemCount: visibleDates.length,
                        itemBuilder: (context, index) {
                          final dateKey = visibleDates[index];
                          final date = _parseDate(dateKey);
                          final summary = widget.logController.summaryForDate(
                            dateKey,
                            fallbackSettings,
                          );
                          final isSelected = index == activeIndex;
                          final isRowToday = dateKey == todayStr;
                          final hasBar = summary.mealCount > 0 || isRowToday;
                          final status = summary.settingsSnapshot.evaluateRange(
                            summary.totalCalories,
                            summary.settingsSnapshot.calorieRange,
                          );

                          return _CalendarBarRow(
                            key: Key('calendar_day_$dateKey'),
                            date: date,
                            weekdayLabel: _weekdays[date.weekday - 1],
                            showYear: date.year != logicalToday.year,
                            isToday: isRowToday,
                            isSelected: isSelected,
                            hasBar: hasBar,
                            summary: summary,
                            status: status,
                            horizontalPadding: _rowHorizontalPad,
                            dateColumnWidth: _dateColumnWidth,
                            dateToBarGap: _dateToBarGap,
                            barToPercentGap: _barToPercentGap,
                            percentColumnWidth: _percentColumnWidth,
                            onTap: () => _selectIndex(index),
                          );
                        },
                      ),
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: PlateEdgeFadeMask(
                          color: AppColors.surface,
                          height: 18,
                          fromTop: true,
                        ),
                      ),
                      const Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: PlateEdgeFadeMask(
                          color: AppColors.surface,
                          height: 12,
                          fromTop: false,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        );
      },
    );
  }
}

class _CalendarBarRow extends StatelessWidget {
  const _CalendarBarRow({
    super.key,
    required this.date,
    required this.weekdayLabel,
    required this.showYear,
    required this.isToday,
    required this.isSelected,
    required this.hasBar,
    required this.summary,
    required this.status,
    required this.horizontalPadding,
    required this.dateColumnWidth,
    required this.dateToBarGap,
    required this.barToPercentGap,
    required this.percentColumnWidth,
    required this.onTap,
  });

  final DateTime date;
  final String weekdayLabel;
  final bool showYear;
  final bool isToday;
  final bool isSelected;
  final bool hasBar;
  final DailyCalorieSummary summary;
  final DietGoalStatus status;
  final double horizontalPadding;
  final double dateColumnWidth;
  final double dateToBarGap;
  final double barToPercentGap;
  final double percentColumnWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    final dateText = showYear
        ? '${(date.year % 100).toString().padLeft(2, '0')}.$mm.$dd'
        : '$mm.$dd';
    final calRange = summary.settingsSnapshot.calorieRange;
    final rawRatio = calRange.max > 0
        ? (summary.totalCalories / calRange.max)
        : (summary.totalCalories > 0 ? 1.0 : 0.0);
    final percent = (rawRatio * 100).round();

    final Color percentColor;
    switch (status) {
      case DietGoalStatus.over:
        percentColor = AppColors.danger;
      case DietGoalStatus.inRange:
        percentColor = AppColors.paletteGreen;
      case DietGoalStatus.under:
        percentColor =
            isSelected ? AppColors.textPrimary : AppColors.textSecondary;
    }

    final dateColor = isSelected
        ? AppColors.textPrimary
        : (hasBar
            ? AppColors.textSecondary
            : AppColors.textMuted.withValues(alpha: 0.7));
    final subColor = isSelected
        ? (isToday ? AppColors.textPrimary : AppColors.textSecondary)
        : (hasBar
            ? (isToday ? AppColors.textPrimary : AppColors.textMuted)
            : AppColors.textMuted.withValues(alpha: 0.55));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        child: Row(
              children: [
                // 왼쪽 날짜 라벨
                SizedBox(
                  width: dateColumnWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dateText,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label.copyWith(
                          fontSize: showYear ? 11.5 : 13,
                          height: 1.15,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: dateColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isToday ? '오늘 · $weekdayLabel' : weekdayLabel,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          fontSize: 10.5,
                          height: 1.15,
                          color: subColor,
                          fontWeight:
                              isToday ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: dateToBarGap),

                // 오른쪽: 세그먼트 바(빈 날짜는 점선 바) + 선택 시 테두리 드로잉 + 달성률(%)
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: isSelected ? 1.0 : 0.0),
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    builder: (context, traceProgress, child) {
                      return CustomPaint(
                        foregroundPainter: _BarTraceBorderPainter(
                          progress: traceProgress,
                          color: AppColors.primary,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(2.0),
                          child: child,
                        ),
                      );
                    },
                    child: hasBar
                        ? InsetSegmentedBar(
                            key: Key('calendar_bar_fill_${summary.date}'),
                            actual: summary.totalCalories,
                            range: calRange,
                            accentColor: AppColors.primary,
                            status: status,
                            height: 10.0,
                          )
                        : SizedBox(
                            height: 10.0,
                            child: CustomPaint(
                              key: Key('calendar_empty_mark_${summary.date}'),
                              painter: _DashedBarPlaceholderPainter(
                                color:
                                    AppColors.textMuted.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                  ),
                ),
                SizedBox(width: barToPercentGap),
                SizedBox(
                  width: percentColumnWidth,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      hasBar ? '$percent%' : '-',
                      key: hasBar
                          ? Key('calendar_percent_${summary.date}')
                          : null,
                      maxLines: 1,
                      softWrap: false,
                      style: AppTypography.caption.copyWith(
                        fontSize: 11,
                        fontWeight: hasBar
                            ? (isSelected ? FontWeight.w700 : FontWeight.w600)
                            : FontWeight.w500,
                        color: hasBar
                            ? percentColor
                            : AppColors.textMuted.withValues(alpha: 0.5),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
  }
}

class _DashedBarPlaceholderPainter extends CustomPainter {
  const _DashedBarPlaceholderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1.0 || size.height <= 1.0) return;
    final rect = Rect.fromLTWH(0.5, 0.5, size.width - 1.0, size.height - 1.0);
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    const dashLength = 4.0;
    const gapLength = 3.5;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBarPlaceholderPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _BarTraceBorderPainter extends CustomPainter {
  const _BarTraceBorderPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001 || size.width <= 1.0 || size.height <= 1.0) return;
    final clamped = progress.clamp(0.0, 1.0);
    final rect = Rect.fromLTWH(0.5, 0.5, size.width - 1.0, size.height - 1.0);
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color.withValues(alpha: (clamped * 4.0).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..strokeCap = StrokeCap.round;

    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0.0, metric.length * clamped), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarTraceBorderPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
