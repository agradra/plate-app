import 'package:material_ui/material_ui.dart';

import '../components/common/plate_ui_primitives.dart';
import '../components/settings/data_backup_card.dart';
import '../components/settings/gemini_settings_card.dart';
import '../components/settings/log_card.dart';
import '../components/settings/macro_ratio_bar.dart';
import '../components/settings/nutrient_toggle_card.dart';
import '../components/settings/reset_time_card.dart';
import '../components/settings/screen_awake_card.dart';
import '../components/settings/target_calories_card.dart';
import '../components/settings/tolerance_card.dart';
import '../state/diet_settings_controller.dart';
import '../state/gemini_settings_controller.dart';
import '../state/screen_awake_controller.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// 설정 탭 (좌측, index 0) - 식단 목표·비율·영양소·오차율·리셋시간·AI·백업 관리
class SettingsTab extends StatefulWidget {
  const SettingsTab({
    super.key,
    this.controller,
    this.screenAwakeController,
    this.geminiSettingsController,
    this.onDataRestored,
  });

  final DietSettingsController? controller;
  final ScreenAwakeController? screenAwakeController;
  final GeminiSettingsController? geminiSettingsController;
  final Future<void> Function()? onDataRestored;

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  late DietSettingsController _controller;
  late bool _ownsController;
  late ScreenAwakeController _screenAwakeController;
  late bool _ownsScreenAwakeController;
  late GeminiSettingsController _geminiSettingsController;
  late bool _ownsGeminiSettingsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? DietSettingsController();
    _ownsScreenAwakeController = widget.screenAwakeController == null;
    _screenAwakeController =
        widget.screenAwakeController ?? ScreenAwakeController();
    _ownsGeminiSettingsController = widget.geminiSettingsController == null;
    _geminiSettingsController =
        widget.geminiSettingsController ?? GeminiSettingsController();
  }

  @override
  void didUpdateWidget(covariant SettingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (_ownsController) _controller.dispose();
      _ownsController = widget.controller == null;
      _controller = widget.controller ?? DietSettingsController();
    }
    if (oldWidget.screenAwakeController != widget.screenAwakeController) {
      if (_ownsScreenAwakeController) _screenAwakeController.dispose();
      _ownsScreenAwakeController = widget.screenAwakeController == null;
      _screenAwakeController =
          widget.screenAwakeController ?? ScreenAwakeController();
    }
    if (oldWidget.geminiSettingsController != widget.geminiSettingsController) {
      if (_ownsGeminiSettingsController) _geminiSettingsController.dispose();
      _ownsGeminiSettingsController = widget.geminiSettingsController == null;
      _geminiSettingsController =
          widget.geminiSettingsController ?? GeminiSettingsController();
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    if (_ownsScreenAwakeController) _screenAwakeController.dispose();
    if (_ownsGeminiSettingsController) _geminiSettingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      children: [
        // 1. 목표 칼로리 카드
        TargetCaloriesCard(controller: _controller),

        const SizedBox(height: AppSpacing.md),

        // 2~5. 식단 설정 의존 카드들
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final s = _controller.settings;
            return Column(
              children: [
                // 2. 탄·단·지 비율 바
                MacroRatioBar(
                  settings: s,
                  onChangeMacroRatios: _controller.setMacroRatios,
                  onResetMacroRatios: _controller.resetMacroRatiosToDefault,
                  onChangeSugarRatio: _controller.setSugarRatio,
                  onChangeFatSubRatios: _controller.setFatSubRatios,
                ),
                const SizedBox(height: AppSpacing.md),

                // 3. 표시/기록 영양소 모드 선택 (간단 / 상세)
                NutrientToggleCard(
                  mode: s.nutrientDisplayMode,
                  onChangedMode: _controller.setNutrientDisplayMode,
                ),
                const SizedBox(height: AppSpacing.md),

                // 4. 허용 오차율 & 경고 오차율
                ToleranceCard(
                  tolerancePercent: s.tolerancePercent,
                  warningPercent: s.warningPercent,
                  onChangedTolerance: _controller.setTolerancePercent,
                  onChangedWarning: _controller.setWarningPercent,
                ),
                const SizedBox(height: AppSpacing.md),

                // 5. 하루 리셋 시간 (기존 resetMinute 보존)
                ResetTimeCard(
                  resetHour: s.resetHour,
                  resetMinute: s.resetMinute,
                  onChangedHour: (hour) => _controller.setResetTime(
                    hour: hour,
                    minute: s.resetMinute,
                  ),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: AppSpacing.md),

        // 6. 운동 중 화면 켜짐 유지
        ListenableBuilder(
          listenable: _screenAwakeController,
          builder: (context, _) => ScreenAwakeCard(
            isEnabled: _screenAwakeController.isEnabled,
            onChanged: _screenAwakeController.setEnabled,
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // 7. AI 설정 (Gemini API 키 · 모델명)
        GeminiSettingsCard(controller: _geminiSettingsController),

        const SizedBox(height: AppSpacing.md),

        // 8. 데이터 백업 (내보내기 / 가져오기)
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => DataBackupCard(
            currentSettings: _controller.settings,
            onRestoreSettings: _controller.replaceSettings,
            onDataRestored: widget.onDataRestored,
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // 9. 로그 창
        const LogCard(),

        const SizedBox(height: AppSpacing.md),

        // 10. 앱 버전
        const PlateSectionCard(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('앱 버전', style: AppTypography.body),
              Text('1.0.0', style: AppTypography.bodyMuted),
            ],
          ),
        ),
      ],
    );
  }
}
