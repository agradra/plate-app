import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

/// AppColors 등 토큰을 조합해 다크 매트 위젯 기반 ThemeData를 생성
abstract final class AppTheme {
  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        secondary: AppColors.accent,
        surface: AppColors.surface,
        error: AppColors.danger,
        onPrimary: AppColors.textOnAccent,
        onSecondary: AppColors.textOnAccent,
        onSurface: AppColors.textPrimary,
      ),
      dividerColor: AppColors.border,
      sliderTheme: const SliderThemeData(
        trackHeight: 4,
        inactiveTrackColor: AppColors.surfaceSubtle,
        thumbColor: AppColors.primary,
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );
  }
}
