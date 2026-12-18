import 'package:material_ui/material_ui.dart';
import 'components/common/plate_toast.dart';
import 'screens/main_shell.dart';
import 'theme/app_theme.dart';

/// 플레이트 루트 앱 위젯
class PlateApp extends StatelessWidget {
  const PlateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '플레이트',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      builder: (context, child) =>
          PlateToastHost(child: child ?? const SizedBox.shrink()),
      home: const MainShell(),
    );
  }
}
