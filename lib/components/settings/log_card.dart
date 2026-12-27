import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/app_logger.dart';
import '../../state/popup_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_popup.dart';
import '../common/plate_toast.dart';
import '../common/plate_ui_primitives.dart';

/// 설정 탭에서 앱 로그 창(메모리 세션 로그)을 여는 카드
class LogCard extends StatelessWidget {
  const LogCard({super.key});

  static void open(BuildContext context) {
    PlatePopupScope.of(context).open(
      PlatePopupRequest(
        heightFactor: 0.85,
        title: '로그',
        builder: (_, _) => const _LogViewerBody(),
      ),
    );
  }

  void _openLogPopup(BuildContext context) => open(context);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('settings_log_card'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _openLogPopup(context),
      child: const PlateSectionCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('로그', style: AppTypography.titleMedium),
                  SizedBox(height: AppSpacing.xs),
                  Text(
                    '앱 실행 중 발생한 기록을 확인합니다 (종료 시 초기화)',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _LogViewerBody extends StatefulWidget {
  const _LogViewerBody();

  @override
  State<_LogViewerBody> createState() => _LogViewerBodyState();
}

class _LogViewerBodyState extends State<_LogViewerBody> {
  final Set<AppLogEntry> _expandedEntries = <AppLogEntry>{};

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _levelLabel(AppLogLevel level) {
    switch (level) {
      case AppLogLevel.info:
        return 'INFO';
      case AppLogLevel.warning:
        return 'WARN';
      case AppLogLevel.error:
        return 'ERR';
    }
  }

  Color _levelColor(AppLogLevel level) {
    switch (level) {
      case AppLogLevel.info:
        return AppColors.textSecondary;
      case AppLogLevel.warning:
        return AppColors.warning;
      case AppLogLevel.error:
        return AppColors.danger;
    }
  }

  void _toggleEntry(AppLogEntry entry) {
    if (entry.detail == null || entry.detail!.isEmpty) return;
    setState(() {
      if (!_expandedEntries.remove(entry)) {
        _expandedEntries.add(entry);
      }
    });
  }

  Future<void> _copyAllLogs(List<AppLogEntry> entries) async {
    final text = entries.reversed.map((e) {
      final header =
          '${_formatTime(e.timestamp)} [${_levelLabel(e.level)}] ${e.message}';
      final detail = e.detail;
      if (detail == null || detail.isEmpty) return header;
      final indented = detail.split('\n').map((l) => '  $l').join('\n');
      return '$header\n$indented';
    }).join('\n');
    try {
      await Clipboard.setData(ClipboardData(text: text));
      PlateToast.success('로그를 복사했습니다');
    } on MissingPluginException {
      // 단위/위젯 테스트 환경에서 클립보드 채널이 없는 경우 무시
      PlateToast.success('로그를 복사했습니다');
    } catch (e) {
      AppLogger.error('로그 복사 실패: $e');
      PlateToast.error('로그 복사에 실패했습니다');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: ListenableBuilder(
        listenable: AppLogger.listenable,
        builder: (context, _) {
          final entries = AppLogger.entries;
          if (_expandedEntries.isNotEmpty) {
            if (entries.isEmpty) {
              _expandedEntries.clear();
            } else {
              final activeSet = entries.toSet();
              _expandedEntries.retainWhere(activeSet.contains);
            }
          }

          return Container(
            key: const Key('log_viewer_popup'),
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.border),
            ),
            child: entries.isEmpty
                ? const Center(
                    child: Text(
                      '기록된 로그가 없습니다',
                      style: AppTypography.bodyMuted,
                    ),
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${entries.length}/${AppLogger.maxEntries}',
                                style: AppTypography.caption,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  key: const Key('log_copy_all_btn'),
                                  onTap: () => _copyAllLogs(entries),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      '복사',
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                GestureDetector(
                                  key: const Key('log_clear_btn'),
                                  onTap: AppLogger.clear,
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      '비우기',
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(height: 1, color: AppColors.border),
                      Expanded(
                        child: Stack(
                          children: [
                            SelectionArea(
                              child: ListView.separated(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                itemCount: entries.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: AppSpacing.xs2),
                                itemBuilder: (context, index) {
                              final entry =
                                  entries[entries.length - 1 - index];
                              final hasDetail =
                                  entry.detail != null && entry.detail!.isNotEmpty;
                              final isExpanded =
                                  hasDetail && _expandedEntries.contains(entry);
                              final summaryRow = Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _formatTime(entry.timestamp),
                                    style: AppTypography.caption.copyWith(
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    _levelLabel(entry.level),
                                    style: AppTypography.caption.copyWith(
                                      color: _levelColor(entry.level),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      entry.message,
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (hasDetail) ...[
                                    const SizedBox(width: AppSpacing.xs2),
                                    Text(
                                      isExpanded ? '접기 ▴' : '상세 ▾',
                                      style: AppTypography.caption.copyWith(
                                        fontSize: 10,
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              );

                              if (!hasDetail) return summaryRow;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _toggleEntry(entry),
                                    child: summaryRow,
                                  ),
                                  if (isExpanded)
                                    Container(
                                      margin: const EdgeInsets.only(top: 6),
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusSm,
                                        ),
                                        border: Border.all(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        entry.detail!,
                                        style: AppTypography.caption.copyWith(
                                          fontFamily: 'monospace',
                                          fontSize: 11,
                                          height: 1.4,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                            const Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: PlateEdgeFadeMask(
                                color: Colors.black,
                                height: 14,
                                fromTop: true,
                              ),
                            ),
                            const Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: PlateEdgeFadeMask(
                                color: Colors.black,
                                height: 14,
                                fromTop: false,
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
    );
  }
}
