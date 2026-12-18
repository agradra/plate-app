import 'dart:math' as math;
import 'dart:ui' as ui;

import '../models/ai_meal_models.dart';

/// 업로드 전 대용량 이미지를 리사이즈해 전송 부담을 줄이는 유틸리티
abstract final class ImageUploadOptimizer {
  static const int maxBytes = 500 * 1024;
  static const int maxDimension = 1024;

  static Future<AiAttachedImage> optimize(AiAttachedImage image) async {
    if (image.bytes.length <= maxBytes) return image;

    ui.Codec? probeCodec;
    ui.Image? probeImage;
    ui.Codec? resizeCodec;
    ui.Image? resizeImage;

    try {
      probeCodec = await ui.instantiateImageCodec(image.bytes);
      final probeFrame = await probeCodec.getNextFrame();
      probeImage = probeFrame.image;
      final srcWidth = probeImage.width;
      final srcHeight = probeImage.height;

      final longestSide = math.max(srcWidth, srcHeight);
      if (longestSide <= maxDimension) return image;

      final scale = maxDimension / longestSide;
      final targetWidth = math.max(1, (srcWidth * scale).round());
      final targetHeight = math.max(1, (srcHeight * scale).round());

      resizeCodec = await ui.instantiateImageCodec(
        image.bytes,
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      final resizeFrame = await resizeCodec.getNextFrame();
      resizeImage = resizeFrame.image;

      final byteData =
          await resizeImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return image;
      final resizedBytes = byteData.buffer.asUint8List();
      if (resizedBytes.length >= image.bytes.length) return image;

      return AiAttachedImage(
        bytes: resizedBytes,
        mimeType: 'image/png',
        name: image.name,
      );
    } catch (_) {
      return image;
    } finally {
      probeImage?.dispose();
      probeCodec?.dispose();
      resizeImage?.dispose();
      resizeCodec?.dispose();
    }
  }
}
