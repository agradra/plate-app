import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/daily_record.dart';
import '../../models/diet_settings.dart';
import '../../models/meal_nutrition.dart';
import '../../state/diet_log_controller.dart';
import '../../state/diet_settings_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 좌측 사이드 팝업 내부에 렌더링되는 세로 스크롤형 식단 달력 막대 그래프
/// - 가장 아래가 오늘(index 0), 위로 스크롤할수록 과거 날짜
/// - 왼쪽: 날짜, 오른쪽: 칼로리 가로 막대 + 목표 칼로리 기준 표시선
/// - 오차율(허용/경고)에 따라 막대 색상 변경
/// - 스크롤하거나 항목을 탭하면 해당 날짜로 즉시 식단 화면과 하단 버튼 갱신
class DietCalendarSidebar extends StatefulWidget {
  const DietCalendarSidebar({
    super.key,
    required this.logController,
    required this.settingsController,
  });

  final DietLogController logController;
  final DietSettingsController settingsController;

  static const double rowHeight = 48.0;
  static const double targetLineRatio = 0.72;

  @override
  State<DietCalendarSidebar> createState() => _DietCalendarSidebarState();
}

class _DietCalendarSidebarState extends State<DietCalendarSidebar> {
  static const double _rowHorizontalPad = 12.0;
  static const double _dateColumnWidth = 68.0;
  static const double _dateToBarGap = 8.0;
  static const List<String> _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  late final DateTime _logicalToday;
  late final String _todayStr;
  late final ScrollController _scrollController;

  List<String> _cachedDates = const [];
  int _selectedIndex = 0;
  int _scrollAnimSeq = 0;
  bool _isAnimatingScroll = false;
  Timer? _loadDebounceTimer;

  @override
  void initState() {
    super.initState();
    final settings = widget.settingsController.settings;
    _todayStr = settings.resolveLogicalDate(DateTime.now());
    _logicalToday = _parseDate(_todayStr);

    _cachedDates = _buildVisibleDates(settings);
    final selectedIdx = _cachedDates.indexOf(widget.logController.selectedDate);
    _selectedIndex = selectedIdx >= 0 ? selectedIdx : 0;

    _scrollController = ScrollController(
      initialScrollOffset: _selectedIndex * DietCalendarSidebar.rowHeight,
    );
    _scrollController.addListener(_handleScroll);

    _loadAllSummaries();
  }

  @override
  void dispose() {
    _loadDebounceTimer?.cancel();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  List<String> _buildVisibleDates(DietSettings fallbackSettings) {
    final dates = <String>{_todayStr};
    for (final entry in widget.logController.dailySummaries.entries) {
      if (entry.value.mealCount > 0 && entry.key.compareTo(_todayStr) <= 0) {
        dates.add(entry.key);
      }
    }
    final currentSelected = widget.logController.selectedDate;
    if (currentSelected.compareTo(_todayStr) <= 0) {
      final summary = widget.logController.summaryForDate(
        currentSelected,
        fallbackSettings,
      );
      if (summary.mealCount > 0) {
        dates.add(currentSelected);
      }
    }
    final sorted = dates.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  Future<void> _loadAllSummaries() async {
    final settings = widget.settingsController.settings;
    await widget.logController.loadCalendarSummaries(
      endDate: _todayStr,
      fallbackSettings: settings,
    );
    if (!mounted) return;
    final updated = _buildVisibleDates(widget.settingsController.settings);
    final idx = updated.indexOf(widget.logController.selectedDate);
    final nextSelected = idx >= 0 ? idx : 0;
    setState(() {
      _cachedDates = updated;
      _selectedIndex = nextSelected;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final targetOffset = nextSelected * DietCalendarSidebar.rowHeight;
      if ((_scrollController.offset - targetOffset).abs() > 0.5) {
        _scrollAnimSeq++;
        _isAnimatingScroll = true;
        _scrollController.jumpTo(targetOffset);
        _isAnimatingScroll = false;
      }
    });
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

  void _scheduleLoadDate(String dateStr) {
    _loadDebounceTimer?.cancel();
    _loadDebounceTimer = Timer(const Duration(milliseconds: 60), () {
      if (!mounted) return;
      if (widget.logController.selectedDate != dateStr) {
        widget.logController.loadDate(
          dateStr,
          widget.settingsController.settings,
        );
      }
    });
  }

  void _handleScroll() {
    if (!_scrollController.hasClients || _cachedDates.isEmpty) return;
    if (_isAnimatingScroll) return;

    final offset = _scrollController.offset;
    final index = (offset / DietCalendarSidebar.rowHeight)
        .round()
        .clamp(0, _cachedDates.length - 1);

    if (index != _selectedIndex) {
      setState(() {
        _selectedIndex = index;
      });
      _scheduleLoadDate(_cachedDates[index]);
    }
  }

  bool _handleScrollEnd(ScrollEndNotification notification) {
    if (!_scrollController.hasClients ||
        _cachedDates.isEmpty ||
        _isAnimatingScroll) {
      return false;
    }
    final clampedIndex = _selectedIndex.clamp(0, _cachedDates.length - 1);
    final targetOffset = clampedIndex * DietCalendarSidebar.rowHeight;
    if ((_scrollController.offset - targetOffset).abs() <= 0.5) {
      return false;
    }

    final seq = ++_scrollAnimSeq;
    _isAnimatingScroll = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients || seq != _scrollAnimSeq) {
        return;
      }
      _scrollController
          .animateTo(
        targetOffset,
        duration: AppMotion.fast,
        curve: AppMotion.standardCurve,
      )
          .whenComplete(() {
        if (seq == _scrollAnimSeq) {
          _isAnimatingScroll = false;
        }
      });
    });
    return false;
  }

  void _selectIndex(int index) {
    if (_cachedDates.isEmpty) return;
    _loadDebounceTimer?.cancel();
    final clamped = index.clamp(0, _cachedDates.length - 1);
    final dateStr = _cachedDates[clamped];
    setState(() {
      _selectedIndex = clamped;
    });
    if (widget.logController.selectedDate != dateStr) {
      widget.logController.loadDate(
        dateStr,
        widget.settingsController.settings,
      );
    }
    if (!_scrollController.hasClients) return;
    final targetOffset = clamped * DietCalendarSidebar.rowHeight;
    if ((_scrollController.offset - targetOffset).abs() <= 0.5) return;

    final seq = ++_scrollAnimSeq;
    _isAnimatingScroll = true;
    _scrollController
        .animateTo(
      targetOffset,
      duration: AppMotion.normal,
      curve: AppMotion.standardCurve,
    )
        .whenComplete(() {
      if (seq == _scrollAnimSeq) {
        _isAnimatingScroll = false;
      }
    });
  }

  Color _barColorFor(DailyCalorieSummary summary, {required bool isToday}) {
    if (summary.mealCount <= 0) {
      return AppColors.surfaceSubtle;
    }
    final status = isToday
        ? summary.settingsSnapshot.evaluateUpperStatus(
            summary.totalCalories,
            summary.targetCalories,
          )
        : summary.settingsSnapshot.evaluateProgress(
            summary.totalCalories,
            summary.targetCalories,
          );
    switch (status) {
      case DietGoalStatus.success:
        return AppColors.accent;
      case DietGoalStatus.warning:
        return AppColors.warning;
      case DietGoalStatus.fail:
        return AppColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.logController,
        widget.settingsController,
      ]),
      builder: (context, _) {
        final fallbackSettings = widget.settingsController.settings;
        final visibleDates = _buildVisibleDates(fallbackSettings);
        _cachedDates = visibleDates;
        final activeIndex = visibleDates.isEmpty
            ? 0
            : _selectedIndex.clamp(0, visibleDates.length - 1);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 세로 스크롤 막대 그래프 본문 (아래=오늘, 위로 갈수록 기록된 과거 날짜)
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final barTrackLeft = _rowHorizontalPad +
                      _dateColumnWidth +
                      _dateToBarGap;
                  final rawTrackWidth = math.max(
                    0.0,
                    constraints.maxWidth - barTrackLeft - _rowHorizontalPad,
                  );
                  final minTrackWidth = math.min(60.0, constraints.maxWidth);
                  final barTrackWidth =
                      rawTrackWidth.clamp(minTrackWidth, constraints.maxWidth);
                  final targetLineX = barTrackLeft +
                      barTrackWidth * DietCalendarSidebar.targetLineRatio;
                  final topPadding = math.max(
                    26.0,
                    constraints.maxHeight - DietCalendarSidebar.rowHeight,
                  );

                  return Stack(
                    children: [
                      // 1. 하단 고정 활성 날짜 선택 영역 (스크롤 시 이 위치의 날짜가 선택됨)
                      Positioned(
                        left: AppSpacing.xs2,
                        right: AppSpacing.xs2,
                        bottom: 0,
                        height: DietCalendarSidebar.rowHeight,
                        child: IgnorePointer(
                          child: Container(
                            key: const Key('calendar_active_slot'),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusSm,
                              ),
                              border: Border.all(
                                color: AppColors.borderStrong,
                                width: 1,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 2. 막대 그래프 스크롤 목록 (reverse: true -> index 0 오늘이 맨 아래)
                      NotificationListener<ScrollEndNotification>(
                        onNotification: _handleScrollEnd,
                        child: ListView.builder(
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
                            final isRowToday = dateKey == _todayStr;
                            final barColor =
                                _barColorFor(summary, isToday: isRowToday);
                            final target = summary.targetCalories;
                            final widthFactor = target > 0 &&
                                    summary.totalCalories > 0
                                ? ((summary.totalCalories / target) *
                                        DietCalendarSidebar.targetLineRatio)
                                    .clamp(0.03, 1.0)
                                : 0.0;

                            return _CalendarBarRow(
                              key: Key('calendar_day_$dateKey'),
                              date: date,
                              weekdayLabel: _weekdays[date.weekday - 1],
                              showYear: date.year != _logicalToday.year,
                              isToday: isRowToday,
                              isSelected: isSelected,
                              summary: summary,
                              barColor: barColor,
                              widthFactor: widthFactor,
                              horizontalPadding: _rowHorizontalPad,
                              dateColumnWidth: _dateColumnWidth,
                              dateToBarGap: _dateToBarGap,
                              onTap: () => _selectIndex(index),
                            );
                          },
                        ),
                      ),

                      // 3. 목표 칼로리 세로 기준 표시선 (모든 막대를 관통)
                      Positioned(
                        key: const Key('calendar_target_line'),
                        left: targetLineX - 0.75,
                        top: 22,
                        bottom: 4,
                        child: IgnorePointer(
                          child: CustomPaint(
                            size: const Size(1.5, double.infinity),
                            painter: _DashedVerticalLinePainter(
                              color: AppColors.primary.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      ),

                      // 4. 기준 표시선 상단 '목표' 라벨
                      Positioned(
                        left: (targetLineX - 18).clamp(
                          barTrackLeft,
                          (constraints.maxWidth - 44).clamp(barTrackLeft, 9999),
                        ),
                        top: 2,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusFull,
                              ),
                            ),
                            child: Text(
                              '목표',
                              style: AppTypography.caption.copyWith(
                                fontSize: 10,
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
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
    required this.summary,
    required this.barColor,
    required this.widthFactor,
    required this.horizontalPadding,
    required this.dateColumnWidth,
    required this.dateToBarGap,
    required this.onTap,
  });

  final DateTime date;
  final String weekdayLabel;
  final bool showYear;
  final bool isToday;
  final bool isSelected;
  final DailyCalorieSummary summary;
  final Color barColor;
  final double widthFactor;
  final double horizontalPadding;
  final double dateColumnWidth;
  final double dateToBarGap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    final dateText = showYear
        ? '${(date.year % 100).toString().padLeft(2, '0')}.$mm.$dd'
        : '$mm.$dd';
    final hasMeals = summary.mealCount > 0;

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
                      color: isSelected
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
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
                      color: isToday
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                      fontWeight:
                          isToday ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: dateToBarGap),

            // 오른쪽 가로 칼로리 막대 + 수치
            Expanded(
              child: Container(
                height: 26,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.surfaceSubtle.withValues(alpha: 0.7)
                      : AppColors.surfaceElevated.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(AppSpacing.bentoInnerRadius),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    if (hasMeals && widthFactor > 0)
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: widthFactor,
                            heightFactor: 1.0,
                            child: AnimatedContainer(
                              key: Key('calendar_bar_fill_${summary.date}'),
                              duration: AppMotion.fast,
                              curve: AppMotion.standardCurve,
                              decoration: BoxDecoration(
                                color: barColor.withValues(
                                  alpha: isSelected ? 0.92 : 0.72,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.bentoInnerRadius,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            hasMeals
                                ? NutrientFormatter.formatComma(
                                    summary.totalCalories.round(),
                                  )
                                : '-',
                            style: AppTypography.caption.copyWith(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: hasMeals
                                  ? AppColors.textPrimary
                                  : AppColors.textMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedVerticalLinePainter extends CustomPainter {
  const _DashedVerticalLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width
      ..strokeCap = StrokeCap.round;

    const dashHeight = 4.0;
    const dashGap = 4.0;
    final x = size.width / 2;
    double y = 0;
    while (y < size.height) {
      final endY = (y + dashHeight).clamp(0.0, size.height);
      canvas.drawLine(Offset(x, y), Offset(x, endY), paint);
      y += dashHeight + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedVerticalLinePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
