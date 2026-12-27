import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../models/ai_meal_models.dart';
import '../../services/app_logger.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/icons/zap_icon.dart';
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
  bool _isCapturing = false;
  int _initSeq = 0;
  Future<void>? _disposeFuture;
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

  Future<void> _disposeControllerSafely(CameraController controller) async {
    try {
      await controller.dispose();
    } catch (_) {}
  }

  bool _reinitRequested = false;
  bool _awaitingPermission = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive && _awaitingPermission) {
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _isBackgrounded = true;
      _initSeq++;
      final controller = _controller;
      if (controller != null) {
        _controller = null;
        _disposeFuture = _disposeControllerSafely(controller);
        if (mounted) {
          setState(() {});
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      _isBackgrounded = false;
      if (_controller == null) {
        if (_isInitInFlight) {
          _reinitRequested = true;
        } else {
          _initCamera();
        }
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
      await _disposeControllerSafely(previousController);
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
          _awaitingPermission = true;
          try {
            status = await Permission.camera.request();
          } finally {
            _awaitingPermission = false;
          }
        }
        if (!mounted || _isBackgrounded || seq != _initSeq) return;
        if (status.isPermanentlyDenied || status.isRestricted) {
          AppLogger.warning('카메라 권한 영구 거부 또는 제한됨 ($status)');
          setState(() {
            _isInitializing = false;
            _needsPermission = true;
            _isPermanentlyDenied = true;
            _errorMessage = '카메라 권한이 거부되어 있습니다.\n설정에서 카메라 권한을 허용해 주세요.';
          });
          return;
        }
        if (!status.isGranted) {
          AppLogger.warning('카메라 권한 미허용 ($status)');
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
        await _disposeControllerSafely(candidate);
        candidate = null;
        return;
      }

      final readyController = candidate;
      candidate = null;
      setState(() {
        _controller = readyController;
        _isInitializing = false;
      });
    } catch (e) {
      if (candidate != null) {
        await _disposeControllerSafely(candidate);
      }
      AppLogger.error('카메라 초기화 실패: $e');
      if (!mounted || _isBackgrounded || seq != _initSeq) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = '카메라를 열 수 없습니다. 권한을 확인해 주세요.';
      });
    } finally {
      _isInitInFlight = false;
      if (_reinitRequested && mounted && !_isBackgrounded && _controller == null) {
        _reinitRequested = false;
        _initCamera();
      } else {
        _reinitRequested = false;
      }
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

  Future<void> _capture(CameraController controller) async {
    if (_isCapturing || !controller.value.isInitialized) return;

    setState(() => _isCapturing = true);
    XFile? capturedFile;
    try {
      capturedFile = await controller.takePicture();
      final bytes = await capturedFile.readAsBytes();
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
    } finally {
      final path = capturedFile?.path;
      if (path != null && path.isNotEmpty) {
        unawaited(
          File(path).delete().catchError((Object _) => File(path)),
        );
      }
    }
  }

  @override
  void dispose() {
    _initSeq++;
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(_disposeControllerSafely(controller));
    }
    super.dispose();
  }

  Widget _buildCameraPreview(CameraController controller) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final rawAspect = controller.value.aspectRatio;
    final previewAspect = (rawAspect > 0)
        ? (isLandscape ? rawAspect : 1 / rawAspect)
        : (3 / 4);

    return LayoutBuilder(
      builder: (context, constraints) {
        return SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: constraints.maxWidth,
              height: constraints.maxWidth / previewAspect,
              child: CameraPreview(controller),
            ),
          ),
        );
      },
    );
  }

  Widget _buildViewfinderBody() {
    if (_isInitializing) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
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
                  Semantics(
                    button: true,
                    label: '설정으로 이동',
                    child: GestureDetector(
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
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Semantics(
                    button: true,
                    label: '다시 시도',
                    child: GestureDetector(
                      key: const Key('camera_retry_permission_btn'),
                      onTap: _initCamera,
                      behavior: HitTestBehavior.opaque,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Text('다시 시도', style: AppTypography.caption),
                      ),
                    ),
                  ),
                ] else
                  Semantics(
                    button: true,
                    label: '권한 요청하기',
                    child: GestureDetector(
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
                  ),
              ],
            ],
          ),
        ),
      );
    }

    final controller = _controller;
    if (controller != null) {
      return _buildCameraPreview(controller);
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.86;
    final controller = _controller;
    final isReady =
        !_isInitializing && _errorMessage == null && controller != null;

    return Container(
      height: sheetHeight,
      decoration: const BoxDecoration(
        color: AppColors.scrim,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    key: const Key('camera_viewfinder'),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(AppSpacing.radiusLg),
                    ),
                    child: Container(
                      width: double.infinity,
                      color: AppColors.scrim,
                      child: _buildViewfinderBody(),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.textPrimary.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusFull,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Semantics(
                      button: true,
                      label: '닫기',
                      child: GestureDetector(
                        key: const Key('camera_close_btn'),
                        onTap: () => Navigator.of(context).pop(),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.scrim.withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 112,
              child: isReady
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Semantics(
                          button: true,
                          toggled: _flashOn,
                          label: _flashOn ? '플래시 끄기' : '플래시 켜기',
                          child: GestureDetector(
                            key: const Key('camera_flash_btn'),
                            onTap: _toggleFlash,
                            behavior: HitTestBehavior.opaque,
                            child: AnimatedContainer(
                              duration: AppMotion.normal,
                              curve: AppMotion.standardCurve,
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: _flashOn
                                    ? AppColors.primary
                                    : AppColors.surfaceElevated,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: ZapIcon(
                                size: 20,
                                isOff: !_flashOn,
                                color: _flashOn
                                    ? AppColors.textOnAccent
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 36),
                        Semantics(
                          button: true,
                          label: '사진 촬영',
                          child: GestureDetector(
                            key: const Key('camera_shutter_btn'),
                            onTap: () => _capture(controller),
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
                        ),
                        const SizedBox(width: 84),
                      ],
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
