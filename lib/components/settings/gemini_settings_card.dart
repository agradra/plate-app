import 'package:material_ui/material_ui.dart';

import '../../services/gemini_service.dart';
import '../../state/gemini_settings_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_toast.dart';
import '../common/plate_ui_primitives.dart';
import '../common/spring_dropdown.dart';
import 'api_key_widgets.dart';

/// 설정 탭에서 Gemini API 키·모델명 입력 및 연결 테스트를 수행하는 카드
class GeminiSettingsCard extends StatefulWidget {
  const GeminiSettingsCard({
    super.key,
    required this.controller,
    this.onLaunchUrl,
    this.embeddedInPopup = false,
  });

  static final Uri aiStudioUri = Uri.parse('https://aistudio.google.com/apikey');

  final GeminiSettingsController controller;
  final Future<bool> Function(Uri uri)? onLaunchUrl;
  final bool embeddedInPopup;

  @override
  State<GeminiSettingsCard> createState() => _GeminiSettingsCardState();
}

class _GeminiSettingsCardState extends State<GeminiSettingsCard> {
  late final TextEditingController _apiKeyController;
  final FocusNode _apiKeyFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _apiKeyController = TextEditingController(text: widget.controller.apiKey);
    _apiKeyFocusNode.addListener(_syncFields);
    widget.controller.addListener(_syncFields);
  }

  @override
  void didUpdateWidget(covariant GeminiSettingsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFields);
      widget.controller.addListener(_syncFields);
      _syncFields();
    }
  }

  void _syncFields() {
    if (!_apiKeyFocusNode.hasFocus &&
        _apiKeyController.text != widget.controller.apiKey) {
      _apiKeyController.text = widget.controller.apiKey;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFields);
    _apiKeyFocusNode.removeListener(_syncFields);
    _apiKeyController.dispose();
    _apiKeyFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleTestConnection() async {
    final result = await widget.controller.testConnection();
    if (!mounted) return;
    switch (result.status) {
      case GeminiTestStatus.valid:
        PlateToast.success(result.shortMessage);
      case GeminiTestStatus.invalidModel:
      case GeminiTestStatus.invalidApiKey:
      case GeminiTestStatus.error:
        PlateToast.error(result.shortMessage);
      case GeminiTestStatus.idle:
      case GeminiTestStatus.testing:
        break;
    }
  }

  Color _apiKeyBorderColor(GeminiTestStatus status) {
    switch (status) {
      case GeminiTestStatus.valid:
      case GeminiTestStatus.invalidModel:
        return AppColors.accent;
      case GeminiTestStatus.invalidApiKey:
        return AppColors.danger;
      case GeminiTestStatus.idle:
      case GeminiTestStatus.testing:
      case GeminiTestStatus.error:
        return Colors.transparent;
    }
  }

  Color _modelBorderColor(GeminiTestStatus status) {
    switch (status) {
      case GeminiTestStatus.valid:
        return AppColors.accent;
      case GeminiTestStatus.invalidModel:
        return AppColors.danger;
      case GeminiTestStatus.idle:
      case GeminiTestStatus.testing:
      case GeminiTestStatus.invalidApiKey:
      case GeminiTestStatus.error:
        return Colors.transparent;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final status = widget.controller.testStatus;
        final isTesting = widget.controller.isTesting;
        final statusMessage = widget.controller.statusMessage;
        final isSuccess = status == GeminiTestStatus.valid;

        final aiStudioPill = PlateExternalLinkPill(
          key: const Key('gemini_ai_studio_link'),
          label: 'Google AI Studio',
          onTap: () => launchExternalUrlWithToast(
            GeminiSettingsCard.aiStudioUri,
            onLaunchUrl: widget.onLaunchUrl,
            errorMessage: 'Google AI Studio를 열 수 없습니다',
          ),
        );
        const descriptionText = Text(
          '식단 분석에 사용할 Gemini API 키와 모델명을 설정합니다',
          style: AppTypography.caption,
        );

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.embeddedInPopup) ...[
              descriptionText,
              const SizedBox(height: AppSpacing.sm),
              aiStudioPill,
            ] else ...[
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'AI 설정 (Gemini)',
                      style: AppTypography.titleMedium,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  aiStudioPill,
                ],
              ),
              const SizedBox(height: 4),
              descriptionText,
            ],
            const SizedBox(height: AppSpacing.md),
              const Text('API 키', style: AppTypography.caption),
              const SizedBox(height: 6),
              PlateSecretKeyField(
                fieldKey: const Key('gemini_api_key_input'),
                visibilityButtonKey:
                    const Key('gemini_api_key_visibility_btn'),
                controller: _apiKeyController,
                focusNode: _apiKeyFocusNode,
                enabled: !isTesting,
                hintText: 'AIza...',
                borderColor: _apiKeyBorderColor(status),
                onChanged: widget.controller.setApiKey,
              ),
              const SizedBox(height: AppSpacing.md2),
              const Text('모델', style: AppTypography.caption),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: AnimatedContainer(
                      height: 44,
                      duration: AppMotion.fast,
                      curve: AppMotion.standardCurve,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        border: Border.all(
                          color: _modelBorderColor(status),
                          width: 1.2,
                        ),
                      ),
                      child: SpringDropdown<String>(
                        key: const Key('gemini_model_dropdown'),
                        height: 41.6,
                        align: SpringDropdownAlign.stretch,
                        direction: SpringDropdownDirection.auto,
                        disabled: isTesting,
                        backgroundColor: AppColors.surfaceElevated,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                        triggerPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md2,
                        ),
                        triggerTextStyle: AppTypography.body,
                        options: [
                          for (final spec in widget.controller.availableModels)
                            SpringDropdownOption<String>(
                              value: spec.id,
                              label: spec.label,
                              itemKey: Key('gemini_model_option_${spec.id}'),
                            ),
                        ],
                        value: widget.controller.model,
                        onSelect: widget.controller.setModel,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Semantics(
                    button: true,
                    label: 'Gemini 연결 테스트',
                    child: GestureDetector(
                      key: const Key('gemini_test_btn'),
                      onTap: isTesting ? null : _handleTestConnection,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        alignment: Alignment.center,
                        child: isTesting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.textOnAccent,
                                ),
                              )
                            : Text(
                                '테스트',
                                style: AppTypography.label.copyWith(
                                  color: AppColors.textOnAccent,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              if (status != GeminiTestStatus.idle &&
                  !isTesting &&
                  statusMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  key: const Key('gemini_test_status'),
                  children: [
                    Icon(
                      isSuccess
                          ? Icons.check_circle_outline_rounded
                          : Icons.error_outline_rounded,
                      size: 15,
                      color: isSuccess ? AppColors.accent : AppColors.danger,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        statusMessage,
                        style: AppTypography.caption.copyWith(
                          color: isSuccess ? AppColors.accent : AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
        );
        if (widget.embeddedInPopup) return content;
        return PlateSectionCard(child: content);
      },
    );
  }
}
