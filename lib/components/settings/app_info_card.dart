import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_licenses.dart';
import '../../services/database_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/lucide_icon.dart';
import '../common/plate_toast.dart';
import 'api_key_widgets.dart';

/// 설정 > 앱 정보 팝업 본문 (앱 · 개발자 정보 및 오픈소스 라이선스)
class AppInfoCard extends StatefulWidget {
  const AppInfoCard({super.key});

  @override
  State<AppInfoCard> createState() => _AppInfoCardState();
}

class _AppInfoCardState extends State<AppInfoCard> {
  final Set<String> _expandedNames = <String>{};
  String _dbPath = DatabaseService.dbName;

  @override
  void initState() {
    super.initState();
    registerAppThirdPartyLicenses();
    _loadDbPath();
    if (!AppInfoMetadata.isLoaded) {
      _loadPackageInfo();
    }
  }

  Future<void> _loadPackageInfo() async {
    await AppInfoMetadata.loadFromPlatform();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _loadDbPath() async {
    try {
      final path = await DatabaseService.resolveDatabasePath();
      if (!mounted) return;
      setState(() => _dbPath = path);
    } catch (_) {
      // 테스트 환경 등 sqflite 플랫폼 채널 미지원 시 파일명 유지
    }
  }

  Future<void> _copyDbPath() async {
    await Clipboard.setData(ClipboardData(text: _dbPath));
    if (!mounted) return;
    PlateToast.show('DB 경로를 복사했습니다');
  }

  void _toggleExpanded(String name) {
    setState(() {
      if (!_expandedNames.remove(name)) {
        _expandedNames.add(name);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. 앱 · 개발자 정보
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppSpacing.bentoOuterRadius),
              bottom: Radius.circular(AppSpacing.bentoInnerRadius),
            ),
          ),
          child: Column(
            children: [
              const _InfoRow(label: '앱 이름', value: AppInfoMetadata.appName),
              const Divider(height: 1, color: AppColors.border),
              _InfoRow(
                label: '버전',
                value: AppInfoMetadata.versionWithBuild,
              ),
              const Divider(height: 1, color: AppColors.border),
              const _InfoRow(label: '개발자', value: AppInfoMetadata.developer),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.bentoGap),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppSpacing.bentoInnerRadius),
              bottom: Radius.circular(AppSpacing.bentoOuterRadius),
            ),
          ),
          child: Column(
            children: [
              _InfoRow(
                rowKey: const Key('app_info_github_row'),
                label: '소스 코드',
                value: AppInfoMetadata.sourceRepoLabel,
                trailingIcon: LucideIconType.externalLink,
                onTap: () => launchExternalUrlWithToast(
                  Uri.parse(AppInfoMetadata.sourceRepoUrl),
                  errorMessage: 'GitHub 페이지를 열 수 없습니다',
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              _InfoRow(
                rowKey: const Key('app_info_db_path_row'),
                label: '데이터베이스 경로',
                value: _dbPath,
                multiline: true,
                onTap: _copyDbPath,
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // 3. 오픈소스 · 디자인 크레딧
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(
            '라이선스',
            style: AppTypography.label.copyWith(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs2),
        for (var i = 0; i < kThirdPartyLicenses.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.bentoGap),
          _LicenseAccordionItem(
            entry: kThirdPartyLicenses[i],
            expanded: _expandedNames.contains(kThirdPartyLicenses[i].name),
            borderRadius: _itemRadius(i, kThirdPartyLicenses.length),
            onTap: () => _toggleExpanded(kThirdPartyLicenses[i].name),
          ),
        ],

        const SizedBox(height: AppSpacing.md),

        // 4. Flutter 자동 수집 전체 패키지 라이선스 페이지
        Material(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('app_info_all_licenses_btn'),
            onTap: () {
              showLicensePage(
                context: context,
                applicationName: AppInfoMetadata.appName,
                applicationVersion: 'v${AppInfoMetadata.versionWithBuild}',
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 13,
              ),
              child: Row(
                children: [
                  const LucideIcon(
                    icon: LucideIconType.scrollText,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '모든 오픈소스 라이선스 보기',
                      style: AppTypography.label.copyWith(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const LucideIcon(
                    icon: LucideIconType.chevronRight,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  BorderRadius _itemRadius(int index, int count) {
    if (count <= 1) {
      return BorderRadius.circular(AppSpacing.bentoOuterRadius);
    }
    const outer = Radius.circular(AppSpacing.bentoOuterRadius);
    const inner = Radius.circular(AppSpacing.bentoInnerRadius);
    if (index == 0) {
      return const BorderRadius.vertical(top: outer, bottom: inner);
    }
    if (index == count - 1) {
      return const BorderRadius.vertical(top: inner, bottom: outer);
    }
    return const BorderRadius.all(inner);
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    this.rowKey,
    required this.label,
    required this.value,
    this.multiline = false,
    this.trailingIcon,
    this.onTap,
  });

  final Key? rowKey;
  final String label;
  final String value;
  final bool multiline;
  final LucideIconType? trailingIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment:
            multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: AppTypography.caption.copyWith(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              softWrap: multiline,
              overflow: multiline ? null : TextOverflow.ellipsis,
              style: AppTypography.label.copyWith(
                fontSize: multiline ? 11.5 : 12.5,
                height: multiline ? 1.35 : null,
                color: AppColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (trailingIcon != null) ...[
            const SizedBox(width: 6),
            LucideIcon(
              icon: trailingIcon!,
              size: 13.5,
              color: AppColors.textMuted,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return GestureDetector(
      key: rowKey,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

class _LicenseAccordionItem extends StatelessWidget {
  const _LicenseAccordionItem({
    required this.entry,
    required this.expanded,
    required this.borderRadius,
    required this.onTap,
  });

  final ThirdPartyLicenseEntry entry;
  final bool expanded;
  final BorderRadius borderRadius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('app_info_license_${entry.name}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          entry.name,
                          style: AppTypography.label.copyWith(
                            fontSize: 13.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusFull,
                            ),
                          ),
                          child: Text(
                            entry.licenseBadge,
                            style: AppTypography.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0.0,
                    duration: AppMotion.fast,
                    curve: AppMotion.standardCurve,
                    child: const LucideIcon(
                      icon: LucideIconType.chevronDown,
                      size: 15,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: AppMotion.normal,
                curve: AppMotion.standardCurve,
                alignment: Alignment.topCenter,
                child: expanded
                    ? Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusSm),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.url,
                                style: AppTypography.caption.copyWith(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                entry.licenseText,
                                style: AppTypography.caption.copyWith(
                                  fontSize: 10.5,
                                  height: 1.45,
                                  color: AppColors.textSecondary,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
