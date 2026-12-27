import 'dart:math' as math;
import 'dart:ui' as ui;

import '../models/ai_meal_models.dart';
import 'app_logger.dart';

/// 업로드 전 대용량 이미지를 리사이즈해 전송 부담을 줄이는 유틸리티
abstract final class ImageUploadOptimizer {
  static const int maxBytes = 500 * 1024;
  static const int maxDimension = 1024;

  static Future<AiAttachedImage> optimize(AiAttachedImage image) async {
    if (image.bytes.length <= maxBytes) return image;

    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? resizeCodec;
    ui.Image? resizeImage;

    try {
      // 픽셀 디코딩 없이 헤더만 파싱해 원본 해상도를 조회
      buffer = await ui.ImmutableBuffer.fromUint8List(image.bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final srcWidth = descriptor.width;
      final srcHeight = descriptor.height;

      final longestSide = math.max(srcWidth, srcHeight);
      if (longestSide <= maxDimension) return image;

      final scale = maxDimension / longestSide;
      final targetWidth = math.max(1, (srcWidth * scale).round());
      final targetHeight = math.max(1, (srcHeight * scale).round());

      resizeCodec = await descriptor.instantiateCodec(
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      final resizeFrame = await resizeCodec.getNextFrame();
      resizeImage = resizeFrame.image;

      final byteData =
          await resizeImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return image;
      final resizedBytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      if (resizedBytes.length >= image.bytes.length) return image;

      AppLogger.info(
        '이미지 리사이징 완료 (${(image.bytes.length / 1024).toStringAsFixed(0)}KB → ${(resizedBytes.length / 1024).toStringAsFixed(0)}KB)',
      );
      return AiAttachedImage(
        bytes: resizedBytes,
        mimeType: 'image/png',
        name: image.name,
      );
    } catch (e) {
      AppLogger.warning('이미지 리사이징 실패, 원본 사용: $e');
      return image;
    } finally {
      resizeImage?.dispose();
      resizeCodec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}
