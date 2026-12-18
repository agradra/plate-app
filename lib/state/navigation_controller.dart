import 'package:flutter/widgets.dart';
import '../models/app_tab.dart';
import '../theme/app_motion.dart';
import 'safe_change_notifier.dart';

/// 헤더 버튼과 메인 PageView 간의 탭 전환 상태를 관리하는 컨트롤러
class NavigationController extends ChangeNotifier with SafeChangeNotifier {
  NavigationController({AppTab initialTab = AppTab.diet})
      : _currentTab = initialTab,
        pageController = PageController(initialPage: initialTab.index);

  final PageController pageController;
  AppTab _currentTab;
  int? _animatingTargetIndex;
  int _animSeq = 0;

  AppTab get currentTab => _currentTab;

  /// 헤더 버튼 클릭 시 좌우 슬라이드 애니메이션과 함께 탭 전환
  Future<void> selectTab(AppTab tab) async {
    if (isDisposed || _currentTab == tab) return;

    _currentTab = tab;
    safeNotify();

    if (pageController.hasClients) {
      final seq = ++_animSeq;
      _animatingTargetIndex = tab.index;
      try {
        await pageController.animateToPage(
          tab.index,
          duration: AppMotion.page,
          curve: AppMotion.standardCurve,
        );
      } finally {
        if (!isDisposed && seq == _animSeq) {
          _animatingTargetIndex = null;
        }
      }
    }
  }

  /// PageView 페이지 변경 시 상태 동기화
  void handlePageChanged(int index) {
    if (isDisposed) return;
    // 0 <-> 2처럼 떨어져 있는 탭으로 애니메이션 이동 중 거쳐가는 중간 페이지 무시
    if (_animatingTargetIndex != null && _animatingTargetIndex != index) {
      return;
    }

    final nextTab = AppTab.fromIndex(index);
    if (_currentTab == nextTab) return;

    _currentTab = nextTab;
    safeNotify();
  }

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }
}
