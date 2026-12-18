import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/gemini_service.dart';
import '../../state/gemini_settings_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_toast.dart';
import '../common/plate_ui_primitives.dart';

/// 설정 탭에서 Gemini API 키·모델명 입력 및 연결 테스트를 수행하는 카드
class GeminiSettingsCard extends StatefulWidget {
  const GeminiSettingsCard({
    super.key,
    required this.controller,
    this.onLaunchUrl,
  });

  static final Uri aiStudioUri = Uri.parse('https://aistudio.google.com/apikey');

  final GeminiSettingsController controller;
  final Future<bool> Function(Uri uri)? onLaunchUrl;

  @override
  State<GeminiSettingsCard> createState() => _GeminiSettingsCardState();
}

class _GeminiSettingsCardState extends State<GeminiSettingsCard> {
  late final TextEditingController _apiKeyController;
  late final TextEditingController _modelController;
  final FocusNode _apiKeyFocusNode = FocusNode();
  final FocusNode _modelFocusNode = FocusNode();
  bool _obscureApiKey = true;

  @override
  void initState() {
    super.initState();
    _apiKeyController = TextEditingController(text: widget.controller.apiKey);
    _modelController = TextEditingController(text: widget.controller.model);
    _apiKeyFocusNode.addListener(_syncFields);
    _modelFocusNode.addListener(_syncFields);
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
    if (!_modelFocusNode.hasFocus &&
        _modelController.text != widget.controller.model) {
      _modelController.text = widget.controller.model;
    }
  }

  Future<void> _openAiStudio() async {
    try {
      final launched = widget.onLaunchUrl != null
          ? await widget.onLaunchUrl!(GeminiSettingsCard.aiStudioUri)
          : await launchUrl(
              GeminiSettingsCard.aiStudioUri,
              mode: LaunchMode.externalApplication,
            );
      if (!launched) {
        PlateToast.error('Google AI Studio를 열 수 없습니다');
      }
    } catch (_) {
      PlateToast.error('Google AI Studio를 열 수 없습니다');
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFields);
    _apiKeyFocusNode.removeListener(_syncFields);
    _modelFocusNode.removeListener(_syncFields);
    _apiKeyController.dispose();
    _modelController.dispose();
    _apiKeyFocusNode.dispose();
    _modelFocusNode.dispose();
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

  InputDecoration _buildDecoration({
    required String hintText,
    required Color borderColor,
    Widget? suffixIcon,
  }) {
    final borderSide = borderColor == Colors.transparent
        ? BorderSide.none
        : BorderSide(color: borderColor, width: 1.2);

    return InputDecoration(
      isDense: true,
      hintText: hintText,
      hintStyle: AppTypography.caption,
      filled: true,
      fillColor: AppColors.surfaceElevated,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 4,
        vertical: 12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: borderSide,
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: borderSide,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: borderSide,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: borderColor == Colors.transparent
            ? const BorderSide(color: AppColors.borderStrong, width: 1.2)
            : borderSide,
      ),
    );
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

        return PlateSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'AI 설정 (Gemini)',
                      style: AppTypography.titleMedium,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  GestureDetector(
                    key: const Key('gemini_ai_studio_link'),
                    onTap: _openAiStudio,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusFull,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'AI Studio',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.open_in_new_rounded,
                            size: 13,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                '식단 분석에 사용할 Gemini API 키와 모델명을 설정합니다',
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.md),
              const Text('API 키', style: AppTypography.caption),
              const SizedBox(height: 6),
              TextField(
                key: const Key('gemini_api_key_input'),
                controller: _apiKeyController,
                focusNode: _apiKeyFocusNode,
                enabled: !isTesting,
                obscureText: _obscureApiKey,
                autocorrect: false,
                enableSuggestions: false,
                style: AppTypography.body,
                onChanged: widget.controller.setApiKey,
                decoration: _buildDecoration(
                  hintText: 'AIza...',
                  borderColor: _apiKeyBorderColor(status),
                  suffixIcon: IconButton(
                    key: const Key('gemini_api_key_visibility_btn'),
                    onPressed: () {
                      setState(() => _obscureApiKey = !_obscureApiKey);
                    },
                    icon: Icon(
                      _obscureApiKey
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm + 4),
              const Text('모델명', style: AppTypography.caption),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('gemini_model_input'),
                      controller: _modelController,
                      focusNode: _modelFocusNode,
                      enabled: !isTesting,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: AppTypography.body,
                      onChanged: widget.controller.setModel,
                      decoration: _buildDecoration(
                        hintText: GeminiSettingsController.defaultModel,
                        borderColor: _modelBorderColor(status),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  GestureDetector(
                    key: const Key('gemini_test_btn'),
                    onTap: isTesting ? null : _handleTestConnection,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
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
          ),
        );
      },
    );
  }
}
