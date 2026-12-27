import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/lucide_icon.dart';
import '../common/plate_toast.dart';

/// 외부 브라우저로 URL을 열고 실패 시 토스트로 안내하는 공용 헬퍼
Future<void> launchExternalUrlWithToast(
  Uri uri, {
  Future<bool> Function(Uri uri)? onLaunchUrl,
  String errorMessage = '페이지를 열 수 없습니다',
}) async {
  try {
    final launched = onLaunchUrl != null
        ? await onLaunchUrl(uri)
        : await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      PlateToast.error(errorMessage);
    }
  } catch (_) {
    PlateToast.error(errorMessage);
  }
}

/// 설정 카드 상단/행에 배치하는 외부 포털 바로가기 캡슐 버튼
class PlateExternalLinkPill extends StatelessWidget {
  const PlateExternalLinkPill({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      link: true,
      label: '$label 열기',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTypography.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 4),
              const LucideIcon(
                icon: LucideIconType.externalLink,
                size: 13,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 마스킹 토글 버튼이 포함된 API 키 입력 필드
class PlateSecretKeyField extends StatefulWidget {
  const PlateSecretKeyField({
    super.key,
    this.fieldKey,
    this.visibilityButtonKey,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.onChanged,
    this.enabled = true,
    this.borderColor = Colors.transparent,
  });

  final Key? fieldKey;
  final Key? visibilityButtonKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final Color borderColor;

  @override
  State<PlateSecretKeyField> createState() => _PlateSecretKeyFieldState();
}

class _PlateSecretKeyFieldState extends State<PlateSecretKeyField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final borderSide = widget.borderColor == Colors.transparent
        ? BorderSide.none
        : BorderSide(color: widget.borderColor, width: 1.2);
    final radius = BorderRadius.circular(AppSpacing.radiusSm);

    return TextField(
      key: widget.fieldKey,
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      obscureText: _obscure,
      autocorrect: false,
      enableSuggestions: false,
      style: AppTypography.body,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hintText,
        hintStyle: AppTypography.caption,
        filled: true,
        fillColor: AppColors.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md2,
          vertical: 12,
        ),
        border: OutlineInputBorder(borderRadius: radius, borderSide: borderSide),
        disabledBorder:
            OutlineInputBorder(borderRadius: radius, borderSide: borderSide),
        enabledBorder:
            OutlineInputBorder(borderRadius: radius, borderSide: borderSide),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: widget.borderColor == Colors.transparent
              ? const BorderSide(color: AppColors.borderStrong, width: 1.2)
              : borderSide,
        ),
        suffixIcon: IconButton(
          key: widget.visibilityButtonKey,
          tooltip: _obscure ? '키 표시' : '키 숨기기',
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 18,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
