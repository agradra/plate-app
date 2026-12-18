import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// 화면 꺼짐 방지(WakeLock) 플랫폼 제어 추상화 계층
abstract interface class WakelockService {
  Future<void> setEnabled(bool enabled);
}

/// `wakelock_plus` 기반 실제 기기 WakeLock 구현체
class PlatformWakelockService implements WakelockService {
  const PlatformWakelockService();

  @override
  Future<void> setEnabled(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } on MissingPluginException {
      // 테스트 환경 등 플랫폼 채널이 없는 경우 무시
    }
  }
}
