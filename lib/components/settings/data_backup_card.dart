import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/diet_settings.dart';
import '../../services/app_logger.dart';
import '../../services/backup_file_storage.dart';
import '../../services/diet_backup_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_confirm_dialog.dart';
import '../common/plate_toast.dart';
import '../common/plate_ui_primitives.dart';

/// 식단 설정 및 기록 JSON 파일 내보내기/가져오기 카드
class DataBackupCard extends StatefulWidget {
  const DataBackupCard({
    super.key,
    required this.currentSettings,
    required this.onRestoreSettings,
    this.onDataRestored,
    this.confirmBeforeImport = true,
    this.backupService = const DietBackupService(),
    this.fileStorage = const FilePickerBackupStorage(),
  });

  final DietSettings currentSettings;
  final FutureOr<void> Function(DietSettings) onRestoreSettings;
  final Future<void> Function()? onDataRestored;
  final bool confirmBeforeImport;
  final DietBackupService backupService;
  final BackupFileStorage fileStorage;

  @override
  State<DataBackupCard> createState() => _DataBackupCardState();
}

class _DataBackupCardState extends State<DataBackupCard> {
  bool _isBusy = false;

  String _buildBackupFileName() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    return 'plate_backup_$y$m${d}_$hh$mm$ss.json';
  }

  Future<void> _handleExport() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final jsonString = await widget.backupService.exportJson(
        currentSettings: widget.currentSettings,
      );
      final fileName = _buildBackupFileName();
      final saved = await widget.fileStorage.saveJsonFile(
        fileName: fileName,
        content: jsonString,
      );
      if (saved == null) return;

      AppLogger.info('백업 파일 저장 완료: $fileName');
      PlateToast.success('백업 파일을 저장했습니다');
    } catch (e) {
      AppLogger.error('백업 파일 저장 실패: $e');
      PlateToast.error('백업 파일 저장에 실패했습니다');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<bool> _confirmImport() async {
    if (!widget.confirmBeforeImport) return true;
    return showPlateConfirmDialog(
      context,
      title: '백업 데이터 복원',
      message: '선택한 백업 파일로 현재 설정과 식단/즐겨찾기 기록을 복원합니다. 계속하시겠습니까?',
      confirmLabel: '복원',
      confirmButtonKey: const Key('backup_import_confirm'),
    );
  }

  Future<void> _handleImport() async {
    if (_isBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isBusy = true);
    try {
      final rawJson = await widget.fileStorage.pickJsonFile();
      if (rawJson == null || rawJson.isEmpty) return;

      if (!mounted) return;
      final confirmed = await _confirmImport();
      if (!confirmed || !mounted) return;

      final result = await widget.backupService.importJson(
        rawJson,
        onRestoreSettings: widget.onRestoreSettings,
      );

      if (result.success) {
        await widget.onDataRestored?.call();
        AppLogger.info(
          '백업 복원 완료 (${result.restoredRecords}일, ${result.restoredMeals}건)',
        );
        PlateToast.success(
          '복원 완료 (날짜 ${result.restoredRecords}일, 식사 ${result.restoredMeals}건)',
        );
      } else {
        final msg = result.errorMessage ?? '가져오기에 실패했습니다.';
        AppLogger.error('백업 복원 실패: $msg');
        PlateToast.error(msg);
      }
    } catch (e) {
      AppLogger.error('백업 파일 읽기 실패: $e');
      PlateToast.error('백업 파일을 불러오지 못했습니다');
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PlateSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('데이터 백업', style: AppTypography.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            '식단 기록과 날짜별 설정 스냅샷을 JSON 파일로 저장·복원합니다',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          Opacity(
            opacity: _isBusy ? 0.55 : 1.0,
            child: Row(
              children: [
                Expanded(
                  child: _BackupButton(
                    key: const Key('backup_export_btn'),
                    label: '내보내기',
                    icon: Icons.upload_outlined,
                    onTap: _isBusy ? null : _handleExport,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _BackupButton(
                    key: const Key('backup_import_btn'),
                    label: '가져오기',
                    icon: Icons.download_outlined,
                    onTap: _isBusy ? null : _handleImport,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BackupButton extends StatelessWidget {
  const _BackupButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: AppColors.textPrimary),
            const SizedBox(width: 6),
            Text(label, style: AppTypography.label),
          ],
        ),
      ),
    );
  }
}
