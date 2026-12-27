import '../models/ai_meal_models.dart';
import 'database_service.dart';
import 'gemini/gemini_http_transport.dart';
import 'preferences_service.dart';

/// 앱 전역 데이터 서비스(설정 + SQLite DB) 컨테이너
class AppServices {
  AppServices._({
    required this.preferences,
    required this.database,
    required this.geminiModelCatalog,
  });

  static AppServices? _instance;
  static Future<AppServices>? _initializing;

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
  final GeminiModelCatalog geminiModelCatalog;

  static Future<AppServices> init() async {
    final existing = _instance;
    if (existing != null) return existing;
    final inFlight = _initializing;
    if (inFlight != null) return inFlight;

    final future = _create();
    _initializing = future;
    try {
      final services = await future;
      _instance = services;
      return services;
    } finally {
      if (identical(_initializing, future)) {
        _initializing = null;
      }
    }
  }

  static Future<AppServices> _create() async {
    final preferences = await PreferencesService.init();
    final geminiModelCatalog = await GeminiModelCatalog.load();
    return AppServices._(
      preferences: preferences,
      database: DatabaseService(),
      geminiModelCatalog: geminiModelCatalog,
    );
  }

  Future<void> dispose() async {
    GeminiHttpTransport.closeSharedClient();
    await database.close();
    if (identical(_instance, this)) {
      _instance = null;
    }
  }
}
