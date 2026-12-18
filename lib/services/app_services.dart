import 'database_service.dart';
import 'preferences_service.dart';

/// 앱 전역 데이터 서비스(설정 + SQLite DB) 컨테이너
class AppServices {
  AppServices._({
    required this.preferences,
    required this.database,
  });

  static AppServices? _instance;

  static bool get isInitialized => _instance != null;

  static AppServices get instance {
    final current = _instance;
    if (current == null) {
      throw StateError(
        'AppServices가 아직 초기화되지 않았습니다. main()에서 AppServices.init()을 먼저 호출하세요.',
      );
    }
    return current;
  }

  final PreferencesService preferences;
  final DatabaseService database;

  static Future<AppServices> init() async {
    final existing = _instance;
    if (existing != null) return existing;

    final preferences = await PreferencesService.init();
    final services = AppServices._(
      preferences: preferences,
      database: DatabaseService(),
    );
    _instance = services;
    return services;
  }
}
