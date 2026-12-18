import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../models/ai_meal_models.dart';
import '../../services/app_logger.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/plate_toast.dart';

/// 별도 화면 전환 없이 하단 팝업으로 바로 띄우는 무음 카메라 뷰
/// - 하단 버튼은 플래시 전환과 촬영 버튼 2개만 배치
class CameraCapturePopup extends StatefulWidget {
  const CameraCapturePopup({super.key});

  static Future<AiAttachedImage?> show(BuildContext context) {
    return showModalBottomSheet<AiAttachedImage>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CameraCapturePopup(),
    );
  }

  @override
  State<CameraCapturePopup> createState() => _CameraCapturePopupState();
}

class _CameraCapturePopupState extends State<CameraCapturePopup>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _isInitializing = true;
  bool _isInitInFlight = false;
  bool _isBackgrounded = false;
  bool _isTogglingFlash = false;
  int _initSeq = 0;
  Future<void>? _disposeFuture;
  bool _isCapturing = false;
  bool _flashOn = false;
  bool _needsPermission = false;
  bool _isPermanentlyDenied = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _isBackgrounded = true;
      _initSeq++;
      final controller = _controller;
      if (controller != null) {
        _controller = null;
        _disposeFuture = controller.dispose();
        if (mounted) {
          setState(() {});
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      _isBackgrounded = false;
      if (_controller == null && !_isInitInFlight) {
        _initCamera();
      }
    }
  }

  Future<void> _initCamera() async {
    if (_isInitInFlight || _isBackgrounded) return;
    _isInitInFlight = true;
    final seq = ++_initSeq;

    final pendingDispose = _disposeFuture;
    if (pendingDispose != null) {
      await pendingDispose;
      _disposeFuture = null;
    }

    final previousController = _controller;
    _controller = null;
    if (previousController != null) {
      await previousController.dispose();
    }

    if (!mounted || _isBackgrounded || seq != _initSeq) {
      _isInitInFlight = false;
      return;
    }

    setState(() {
      _isInitializing = true;
      _errorMessage = null;
      _needsPermission = false;
      _isPermanentlyDenied = false;
      _flashOn = false;
    });

    CameraController? candidate;
    try {
      try {
        var status = await Permission.camera.status;
        if (!status.isGranted) {
          status = await Permission.camera.request();
        }
        if (!mounted || _isBackgrounded || seq != _initSeq) return;
        if (status.isPermanentlyDenied || status.isRestricted) {
          setState(() {
            _isInitializing = false;
            _needsPermission = true;
            _isPermanentlyDenied = true;
            _errorMessage = '카메라 권한이 거부되어 있습니다.\n설정에서 카메라 권한을 허용해 주세요.';
          });
          return;
        }
        if (!status.isGranted) {
          setState(() {
            _isInitializing = false;
            _needsPermission = true;
            _errorMessage = '음식 사진을 촬영하려면 카메라 권한이 필요합니다.';
          });
          return;
        }
      } on MissingPluginException {
        // 데스크톱/테스트 환경 등 permission_handler 미지원 시 camera 초기화로 진행
      }

      final cameras = await availableCameras();
      if (!mounted || _isBackgrounded || seq != _initSeq) return;
      if (cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
          _errorMessage = '사용 가능한 카메라가 없습니다';
        });
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      candidate = CameraController(
        backCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await candidate.initialize();
      try {
        await candidate.setFlashMode(FlashMode.off);
      } catch (_) {
        // 일부 기기에서 플래시 제어 미지원 시 무시
      }

      if (!mounted || _isBackgrounded || seq != _initSeq) {
        await candidate.dispose();
        candidate = null;
        return;
      }
      setState(() {
        _controller = candidate;
        candidate = null;
        _isInitializing = false;
      });
    } catch (e) {
      await candidate?.dispose();
      AppLogger.error('카메라 초기화 실패: $e');
      if (!mounted || _isBackgrounded || seq != _initSeq) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = '카메라를 열 수 없습니다. 권한을 확인해 주세요.';
      });
    } finally {
      _isInitInFlight = false;
    }
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (_isCapturing ||
        _isTogglingFlash ||
        controller == null ||
        !controller.value.isInitialized) {
      return;
    }
    _isTogglingFlash = true;
    final nextFlash = !_flashOn;
    try {
      await controller.setFlashMode(
        nextFlash ? FlashMode.torch : FlashMode.off,
      );
      if (!mounted) return;
      setState(() => _flashOn = nextFlash);
    } catch (e) {
      AppLogger.warning('플래시 전환 미지원: $e');
    } finally {
      _isTogglingFlash = false;
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (_isCapturing || controller == null || !controller.value.isInitialized) {
      return;
    }

    setState(() => _isCapturing = true);
    try {
      final xFile = await controller.takePicture();
      final bytes = await xFile.readAsBytes();
      if (_flashOn) {
        try {
          await controller.setFlashMode(FlashMode.off);
        } catch (_) {}
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        AiAttachedImage(
          bytes: bytes,
          mimeType: 'image/jpeg',
          name: 'camera_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      );
    } catch (e) {
      AppLogger.error('카메라 촬영 실패: $e');
      if (!mounted) return;
      PlateToast.error('사진 촬영에 실패했습니다');
      setState(() => _isCapturing = false);
    }
  }

  @override
  void dispose() {
    _initSeq++;
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.82;

    return Container(
      height: sheetHeight,
      decoration: const BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        bottom: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_isInitializing)
              const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            else if (_errorMessage != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _errorMessage!,
                        style: AppTypography.bodyMuted,
                        textAlign: TextAlign.center,
                      ),
                      if (_needsPermission) ...[
                        const SizedBox(height: AppSpacing.md),
                        if (_isPermanentlyDenied) ...[
                          GestureDetector(
                            key: const Key('camera_open_settings_btn'),
                            onTap: openAppSettings,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusFull,
                                ),
                              ),
                              child: Text(
                                '설정으로 이동',
                                style: AppTypography.label.copyWith(
                                  color: AppColors.textOnAccent,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          GestureDetector(
                            key: const Key('camera_retry_permission_btn'),
                            onTap: _initCamera,
                            behavior: HitTestBehavior.opaque,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: Text(
                                '다시 시도',
                                style: AppTypography.caption,
                              ),
                            ),
                          ),
                        ] else
                          GestureDetector(
                            key: const Key('camera_request_permission_btn'),
                            onTap: _initCamera,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusFull,
                                ),
                              ),
                              child: Text(
                                '권한 요청하기',
                                style: AppTypography.label.copyWith(
                                  color: AppColors.textOnAccent,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              )
            else if (_controller != null)
              Center(child: CameraPreview(_controller!)),

            // 좌측 상단 닫기 버튼
            Positioned(
              top: 12,
              left: 12,
              child: GestureDetector(
                key: const Key('camera_close_btn'),
                onTap: () => Navigator.of(context).pop(),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ),

            // 하단 컨트롤: 카메라 준비 완료 시에만 플래시 + 촬영 버튼 표시
            if (!_isInitializing && _errorMessage == null && _controller != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 24,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      key: const Key('camera_flash_btn'),
                      onTap: _toggleFlash,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _flashOn
                              ? AppColors.primary
                              : AppColors.background.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          _flashOn
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                          size: 22,
                          color: _flashOn
                              ? AppColors.textOnAccent
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 36),
                    GestureDetector(
                      key: const Key('camera_shutter_btn'),
                      onTap: _capture,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 72,
                        height: 72,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.textPrimary,
                            width: 3,
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _isCapturing
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 84),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
