import 'package:material_ui/material_ui.dart';

import '../components/common/icons/bookmark_icon.dart';
import '../components/common/icons/calendar_icon.dart';
import '../components/common/icons/pencil_icon.dart';
import '../components/common/icons/sparkles_icon.dart';
import '../components/common/icons/utensils_crossed_icon.dart';
import '../components/common/liquid_gooey_menu.dart';
import '../components/common/plate_popup.dart';
import '../components/common/plate_side_popup.dart';
import '../components/common/plate_toast.dart';
import '../components/common/plate_ui_primitives.dart';
import '../components/diet/ai_meal_analysis_popup.dart';
import '../components/diet/diet_calendar_sidebar.dart';
import '../components/diet/diet_progress_header.dart';
import '../components/diet/direct_meal_entry_popup.dart';
import '../components/diet/favorite_meals_popup.dart';
import '../components/diet/meal_action_popup.dart';
import '../components/diet/meal_entry_card.dart';
import '../models/favorite_meal.dart';
import '../models/meal_entry.dart';
import '../models/meal_nutrition.dart';
import '../state/diet_log_controller.dart';
import '../state/diet_settings_controller.dart';
import '../state/favorite_meal_controller.dart';
import '../state/gemini_settings_controller.dart';
import '../state/popup_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// 식단 탭 (우측, index 2) - 상단 목표 진행률 위젯 + 뒤로 스크롤되는 식단 목록 + 빠른 추가(+) Gooey 메뉴
class DietTab extends StatefulWidget {
  const DietTab({
    super.key,
    this.settingsController,
    this.logController,
    this.favoriteController,
    this.geminiSettingsController,
  });

  final DietSettingsController? settingsController;
  final DietLogController? logController;
  final FavoriteMealController? favoriteController;
  final GeminiSettingsController? geminiSettingsController;

  @override
  State<DietTab> createState() => _DietTabState();
}

class _DietTabState extends State<DietTab> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _collapseProgress = ValueNotifier(0.0);
  double _currentCollapseRange = 1.0;
  final PencilIconController _pencilIconController = PencilIconController();
  final SparklesIconController _sparklesIconController =
      SparklesIconController();
  final BookmarkIconController _bookmarkIconController =
      BookmarkIconController();

  late DietSettingsController _settingsController;
  late bool _ownsSettingsController;
  late GeminiSettingsController _geminiSettingsController;
  late bool _ownsGeminiSettingsController;
  late DietLogController _logController;
  late bool _ownsLogController;
  late FavoriteMealController _favoriteController;
  late bool _ownsFavoriteController;

  @override
  void initState() {
    super.initState();
    _initControllers();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) {
      if (_collapseProgress.value != 0.0) {
        _collapseProgress.value = 0.0;
      }
      return;
    }
    final position = _scrollController.position;
    final clampedOffset =
        position.maxScrollExtent <= 0.0 ? 0.0 : position.pixels;
    final next = (clampedOffset / _currentCollapseRange).clamp(0.0, 1.0);
    if ((_collapseProgress.value - next).abs() > 0.001) {
      _collapseProgress.value = next;
    }
  }

  void _scheduleCollapseSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _handleScroll();
    });
  }

  void _initControllers() {
    _ownsSettingsController = widget.settingsController == null;
    _settingsController = widget.settingsController ?? DietSettingsController();
    _ownsGeminiSettingsController = widget.geminiSettingsController == null;
    _geminiSettingsController =
        widget.geminiSettingsController ?? GeminiSettingsController();

    _ownsLogController = widget.logController == null;
    if (widget.logController != null) {
      _logController = widget.logController!;
    } else {
      final settings = _settingsController.settings;
      final today = settings.resolveLogicalDate(DateTime.now());
      _logController = DietLogController(
        initialDate: today,
        initialSettings: settings,
      )..loadDate(today, settings);
    }

    _ownsFavoriteController = widget.favoriteController == null;
    _favoriteController =
        widget.favoriteController ?? (FavoriteMealController()..load());

    if (_ownsSettingsController) {
      _settingsController.addListener(_handleSettingsChanged);
    }
  }

  @override
  void didUpdateWidget(covariant DietTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settingsController != widget.settingsController) {
      if (_ownsSettingsController) {
        _settingsController.removeListener(_handleSettingsChanged);
        _settingsController.dispose();
      }
      _ownsSettingsController = widget.settingsController == null;
      _settingsController = widget.settingsController ?? DietSettingsController();
      if (_ownsSettingsController) {
        _settingsController.addListener(_handleSettingsChanged);
      }
    }
    if (oldWidget.logController != widget.logController) {
      if (_ownsLogController) _logController.dispose();
      _ownsLogController = widget.logController == null;
      if (widget.logController != null) {
        _logController = widget.logController!;
      } else {
        final settings = _settingsController.settings;
        final today = settings.resolveLogicalDate(DateTime.now());
        _logController = DietLogController(
          initialDate: today,
          initialSettings: settings,
        )..loadDate(today, settings);
      }
    }
    if (oldWidget.favoriteController != widget.favoriteController) {
      if (_ownsFavoriteController) _favoriteController.dispose();
      _ownsFavoriteController = widget.favoriteController == null;
      _favoriteController =
          widget.favoriteController ?? (FavoriteMealController()..load());
    }
    if (oldWidget.geminiSettingsController != widget.geminiSettingsController) {
      if (_ownsGeminiSettingsController) _geminiSettingsController.dispose();
      _ownsGeminiSettingsController = widget.geminiSettingsController == null;
      _geminiSettingsController =
          widget.geminiSettingsController ?? GeminiSettingsController();
    }
  }

  void _handleSettingsChanged() {
    _logController.syncLiveSettings(_settingsController.settings);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _collapseProgress.dispose();
    if (_ownsSettingsController) {
      _settingsController.removeListener(_handleSettingsChanged);
    }
    if (_ownsLogController) _logController.dispose();
    if (_ownsFavoriteController) _favoriteController.dispose();
    if (_ownsSettingsController) _settingsController.dispose();
    if (_ownsGeminiSettingsController) _geminiSettingsController.dispose();
    super.dispose();
  }

  void _handleGooeyOpenChanged(bool isOpen) {
    if (!isOpen) return;
    _pencilIconController.startAnimation();
    _sparklesIconController.startAnimation();
    _bookmarkIconController.startAnimation();
  }

  Future<void> _addMealFromNutrition({
    required String name,
    required MealNutrition nutrition,
    String? memo,
  }) {
    return _logController.addMeal(
      name: name,
      nutrition: nutrition,
      memo: memo,
      currentSettings: _settingsController.settings,
    );
  }

  Future<FavoriteMeal?> _addFavoriteFromNutrition({
    required String name,
    required MealNutrition nutrition,
    String? memo,
    String? folderId,
  }) {
    return _favoriteController.addFavorite(
      name: name,
      nutrition: nutrition,
      memo: memo,
      folderId: folderId,
    );
  }

  void _openDirectEntryPopup() {
    final currentSettings = _settingsController.settings;
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        heightFactor: 1.0,
        title: '식단 직접 입력',
        builder: (_, close) {
          return DirectMealEntryPopup(
            settings: currentSettings,
            onClose: close,
            onSubmit: (draft) async {
              await _addMealFromNutrition(
                name: draft.name,
                nutrition: draft.nutrition,
                memo: draft.memo,
              );
              PlateToast.success('${draft.name} 추가됨');
            },
          );
        },
      ),
    );
  }

  void _openFavoritesPopup() {
    final currentSettings = _settingsController.settings;
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        heightFactor: 0.75,
        title: '즐겨찾기',
        builder: (_, close) {
          return FavoriteMealsPopup(
            controller: _favoriteController,
            settings: currentSettings,
            onClose: close,
            onSelectFavorite: (fav) async {
              await _addMealFromNutrition(
                name: fav.name,
                nutrition: fav.nutrition,
                memo: fav.memo,
              );
              PlateToast.success('${fav.name} 추가됨');
            },
            onAddNewFavorite: (folderId) =>
                _openAddFavoritePopup(folderId: folderId),
            onEditFavorite: _openEditFavoritePopup,
          );
        },
      ),
    );
  }

  void _openEditFavoritePopup(FavoriteMeal fav) {
    final currentSettings = _settingsController.settings;
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        heightFactor: 1.0,
        title: '즐겨찾기 수정',
        builder: (_, close) {
          return DirectMealEntryPopup(
            settings: currentSettings,
            initialValue: MealFormInitialValue(
              name: fav.name,
              nutrition: fav.nutrition,
              memo: fav.memo,
            ),
            submitLabel: '수정 완료',
            onClose: close,
            onSubmit: (draft) async {
              await _favoriteController.updateFavorite(
                id: fav.id,
                name: draft.name,
                nutrition: draft.nutrition,
                memo: draft.memo,
              );
              PlateToast.success('${draft.name} 수정됨');
            },
          );
        },
      ),
    );
  }

  void _openAddFavoritePopup({String? folderId}) {
    final currentSettings = _settingsController.settings;
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        heightFactor: 0.85,
        title: '즐겨찾기 추가',
        builder: (_, close) {
          return DirectMealEntryPopup(
            settings: currentSettings,
            submitLabel: '즐겨찾기 저장',
            onClose: close,
            onSubmit: (draft) async {
              final added = await _addFavoriteFromNutrition(
                name: draft.name,
                nutrition: draft.nutrition,
                memo: draft.memo,
                folderId: folderId,
              );
              if (added == null) {
                PlateToast.warning(
                  '즐겨찾기는 최대 ${FavoriteMealController.maxFavorites}개까지 저장할 수 있습니다',
                );
                return;
              }
              PlateToast.success('즐겨찾기에 추가했습니다');
            },
          );
        },
      ),
    );
  }

  void _openEditMealPopup(MealEntry entry) {
    final currentSettings = _settingsController.settings;
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        heightFactor: 1.0,
        title: '식단 편집',
        builder: (_, close) {
          return DirectMealEntryPopup(
            settings: currentSettings,
            initialValue: MealFormInitialValue(
              name: entry.name,
              nutrition: entry.nutrition,
              memo: entry.memo,
            ),
            submitLabel: '수정 완료',
            onClose: close,
            onSubmit: (draft) async {
              await _logController.updateMeal(
                id: entry.id,
                name: draft.name,
                nutrition: draft.nutrition,
                memo: draft.memo,
                currentSettings: _settingsController.settings,
              );
              PlateToast.success('${draft.name} 수정됨');
            },
          );
        },
      ),
    );
  }

  void _openMealActionsPopup(MealEntry entry) {
    final settings = _settingsController.settings;
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        fitContent: true,
        allowExpand: false,
        title: entry.name,
        builder: (_, close) {
          return MealActionPopup(
            entry: entry,
            settings: settings,
            onEdit: () {
              close();
              _openEditMealPopup(entry);
            },
            onDelete: () {
              _logController.deleteMeal(entry.id);
              close();
              PlateToast.show('${entry.name} 삭제됨');
            },
            onAddToFavorites: () async {
              final added = await _addFavoriteFromNutrition(
                name: entry.name,
                nutrition: entry.nutrition,
                memo: entry.memo,
              );
              close();
              if (added == null) {
                PlateToast.warning(
                  '즐겨찾기는 최대 ${FavoriteMealController.maxFavorites}개까지 저장할 수 있습니다',
                );
                return;
              }
              PlateToast.success('즐겨찾기에 추가했습니다');
            },
            onAddToDiet: () async {
              await _addMealFromNutrition(
                name: entry.name,
                nutrition: entry.nutrition,
                memo: entry.memo,
              );
              close();
              PlateToast.success('${entry.name} 추가됨');
            },
          );
        },
      ),
    );
  }

  String _formatCapsuleDate(String dateStr) {
    final parts = dateStr.split('-');
    if (parts.length != 3) return dateStr;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return dateStr;

    final todayStr = _settingsController.settings.resolveLogicalDate(
      DateTime.now(),
    );
    final todayYear = int.tryParse(todayStr.split('-').first);
    if (todayYear != null && y == todayYear) {
      return '$m월 $d일';
    }
    return '$y.$m.$d';
  }

  void _openCalendarSidebar() {
    PlateSidePopupScope.of(context).open(
      PlateSidePopupRequest(
        title: '식단 달력',
        widthFactor: 0.78,
        builder: (_, _) {
          return DietCalendarSidebar(
            logController: _logController,
            settingsController: _settingsController,
          );
        },
      ),
    );
  }

  void _openAiAnalysisPopup() {
    final currentSettings = _settingsController.settings;
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        heightFactor: 1.0,
        title: 'AI 식단 분석',
        builder: (_, close) {
          return AiMealAnalysisPopup(
            geminiController: _geminiSettingsController,
            dietSettings: currentSettings,
            onClose: close,
            onSaveMeals: (foods) async {
              final items = [
                for (final food in foods)
                  (
                    name: food.name,
                    nutrition: MealNutrition(
                      calories: food.calories ??
                          MealNutrition.computeMacroCalories(
                            carbs: food.carbs ?? 0,
                            protein: food.protein ?? 0,
                            fat: food.fat ?? 0,
                          ),
                      carbs: food.carbs ?? 0,
                      sugar: food.sugar ?? 0,
                      protein: food.protein ?? 0,
                      fat: food.fat ?? 0,
                      saturatedFat: food.saturatedFat ?? 0,
                      transFat: food.transFat ?? 0,
                      sodium: food.sodium ?? 0,
                      cholesterol: food.cholesterol ?? 0,
                    ),
                    memo: food.memo,
                  ),
              ];
              await _logController.addMeals(
                items: items,
                currentSettings: _settingsController.settings,
              );
              PlateToast.success('${foods.length}개 식단이 저장되었습니다');
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([_logController, _settingsController]),
          builder: (context, _) {
            final entries = _logController.entries;
            // 날짜 스냅샷의 목표·비율은 보존하되 표시 영양소 모드는 항상 현재 설정을 반영
            final activeSettings = _logController.activeSettings.copyWith(
              enabledNutrients: _settingsController.settings.enabledNutrients,
            );
            _currentCollapseRange =
                DietProgressHeader.collapseRangeFor(activeSettings);
            final listTopPadding =
                DietProgressHeader.maxHeightFor(activeSettings) +
                    DietProgressHeader.fadeMaskHeight;
            _scheduleCollapseSync();

            return Stack(
              children: [
                // 1. 뒤쪽 식단 목록 레이어 (스크롤 시 위쪽 그래프 카드 뒤로 자연스럽게 이동)
                if (_logController.isLoading && entries.isEmpty)
                  Positioned.fill(
                    top: listTopPadding,
                    child: const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                  )
                else if (entries.isEmpty)
                  Positioned.fill(
                    top: listTopPadding,
                    child: const PlateEmptyState(
                      key: Key('diet_empty_state'),
                      icon: UtensilsCrossedIcon(
                        size: 40,
                        strokeWidth: 1.75,
                        color: AppColors.borderStrong,
                      ),
                      message: '기록된 식단이 없습니다',
                    ),
                  )
                else
                  NotificationListener<ScrollMetricsNotification>(
                    onNotification: (_) {
                      _handleScroll();
                      return false;
                    },
                    child: ListView.separated(
                      key: const Key('diet_scroll_view'),
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        listTopPadding,
                        AppSpacing.md,
                        108,
                      ),
                      itemCount: entries.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.bentoGap),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final cardRadius =
                            AppSpacing.bentoListRadius(index, entries.length);
                        return AnimatedMealEntryCard(
                          key: ValueKey(entry.id),
                          entry: entry,
                          settings: activeSettings,
                          borderRadius: cardRadius,
                          animateEntrance:
                              _logController.isNewlyAdded(entry.id),
                          onEntranceCompleted: () =>
                              _logController.markEntrancePlayed(entry.id),
                          onTap: () => _openMealActionsPopup(entry),
                          onAddToDiet: () async {
                            await _addMealFromNutrition(
                              name: entry.name,
                              nutrition: entry.nutrition,
                              memo: entry.memo,
                            );
                            PlateToast.success('${entry.name} 추가됨');
                          },
                          onDelete: () {
                            _logController.deleteMeal(entry.id);
                            PlateToast.show('${entry.name} 삭제됨');
                          },
                        );
                      },
                    ),
                  ),

                // 2. 앞쪽 상단 고정 그래프 위젯 (스크롤 시 세로 축소 & 간소화)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _collapseProgress,
                    builder: (context, progress, _) {
                      return DietProgressHeader(
                        settings: activeSettings,
                        totalCalories: _logController.totalCalories,
                        nutrientTotals: _logController.nutrientTotals,
                        scrollOffset: progress * _currentCollapseRange,
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),

        // 3. 식단 탭 하단 좌측: 달력 사이드바 열기 캡슐 버튼
        Positioned(
          left: 18,
          bottom: 22,
          child: SafeArea(
            top: false,
            child: ListenableBuilder(
              listenable: Listenable.merge([
                _logController,
                _settingsController,
              ]),
              builder: (context, _) {
                final dateLabel = _formatCapsuleDate(
                  _logController.selectedDate,
                );
                return Semantics(
                  button: true,
                  label: '식단 달력 열기, $dateLabel',
                  child: GestureDetector(
                    key: const Key('diet_calendar_btn'),
                    onTap: _openCalendarSidebar,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusFull,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CalendarIcon(
                            size: 18,
                            color: AppColors.textPrimary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            dateLabel,
                            key: const Key('diet_calendar_date_label'),
                            style: AppTypography.label.copyWith(
                              color: AppColors.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        // 4. 식단 탭 하단 우측: Gooey 빠른 추가(+) 플로팅 메뉴
        Positioned.fill(
          child: SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.bottomRight,
              child: LiquidGooeyMenu(
                buttonSize: 56.0,
                itemSize: 48.0,
                triggerIconSize: 26.0,
                blur: 7.5,
                edgePadding: 18.0,
                fill: AppColors.surfaceSubtle,
                iconColor: AppColors.textPrimary,
                onOpenChanged: _handleGooeyOpenChanged,
                items: [
                  GooeyMenuItem(
                    key: const Key('gooey_action_meal'),
                    offset: const Offset(0, -76),
                    label: '직접 입력',
                    delay: Duration.zero,
                    iconBuilder: (_, color) => PencilIcon(
                      size: 21,
                      color: color,
                      controller: _pencilIconController,
                    ),
                    onTap: _openDirectEntryPopup,
                  ),
                  GooeyMenuItem(
                    key: const Key('gooey_action_ai'),
                    offset: const Offset(-58, -58),
                    label: 'AI 분석',
                    delay: const Duration(milliseconds: 35),
                    iconBuilder: (_, color) => SparklesIcon(
                      size: 21,
                      color: color,
                      controller: _sparklesIconController,
                    ),
                    onTap: _openAiAnalysisPopup,
                  ),
                  GooeyMenuItem(
                    key: const Key('gooey_action_bookmark'),
                    offset: const Offset(-76, 0),
                    label: '즐겨찾기',
                    delay: const Duration(milliseconds: 70),
                    iconBuilder: (_, color) => BookmarkIcon(
                      size: 21,
                      color: color,
                      controller: _bookmarkIconController,
                    ),
                    onTap: _openFavoritesPopup,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
