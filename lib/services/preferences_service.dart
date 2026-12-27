import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences 키 상수 중앙 관리 (예: 목표 칼로리, 사용자 설정 등)
abstract final class PreferenceKeys {
  static const String keepScreenOn = 'keep_screen_on';
  static const String dietSettingsJson = 'diet_settings_json';
  static const String geminiApiKey = 'gemini_api_key';
  static const String geminiModel = 'gemini_model';
  static const String aiEstimationMode = 'ai_estimation_mode';
  static const String aiThinkingId = 'ai_thinking_id';
  static const String aiWebSearchEnabled = 'ai_web_search_enabled';
}

/// 앱 설정값(key-value) 로컬 저장소 서비스 (`shared_preferences` 래퍼)
class PreferencesService {
  PreferencesService(this._prefs);

  final SharedPreferences _prefs;

  static Future<PreferencesService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  String? getString(String key) => _prefs.getString(key);

  Future<bool> setString(String key, String value) =>
      _prefs.setString(key, value);

  int? getInt(String key) => _prefs.getInt(key);

  Future<bool> setInt(String key, int value) => _prefs.setInt(key, value);

  double? getDouble(String key) => _prefs.getDouble(key);

  Future<bool> setDouble(String key, double value) =>
      _prefs.setDouble(key, value);

  bool? getBool(String key) => _prefs.getBool(key);

  Future<bool> setBool(String key, bool value) => _prefs.setBool(key, value);

  Future<bool> remove(String key) => _prefs.remove(key);

  Future<bool> clear() => _prefs.clear();
}
