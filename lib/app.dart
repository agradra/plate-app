import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'components/common/plate_toast.dart';
import 'screens/main_shell.dart';
import 'theme/app_motion.dart';
import 'theme/app_theme.dart';

/// 플레이트 루트 앱 위젯
class PlateApp extends StatelessWidget {
  const PlateApp({super.key});

  /// 입력창(`EditableText` / `TextFieldTapRegion`) 바깥의 화면이나 버튼을 탭하면 포커스를 해제
  static void _handleGlobalPointerDown(PointerDownEvent event) {
    final primaryFocus = FocusManager.instance.primaryFocus;
    if (primaryFocus == null ||
        primaryFocus == FocusManager.instance.rootScope) {
      return;
    }

    final focusRender = primaryFocus.context?.findRenderObject();
    final hitResult = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      hitResult,
      event.position,
      event.viewId,
    );
    for (final entry in hitResult.path) {
      final target = entry.target;
      if (identical(target, focusRender)) return;
      if (target is RenderEditable) return;
      if (target is RenderTapRegion && target.groupId == EditableText) return;
    }

    primaryFocus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '플레이트',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.dark,
      scrollBehavior: const PlateScrollBehavior(),
      builder: (context, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handleGlobalPointerDown,
        child: PlateToastHost(child: child ?? const SizedBox.shrink()),
      ),
      home: const MainShell(),
    );
  }
}
