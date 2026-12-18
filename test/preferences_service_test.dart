import 'package:flutter_test/flutter_test.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('PreferencesService로 int, String, bool, double 값을 저장/조회/삭제할 수 있다',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();

    await prefs.setInt('target_kcal', 2200);
    await prefs.setString('unit', 'g');
    await prefs.setBool('dark_mode', true);
    await prefs.setDouble('target_weight', 70.5);

    expect(prefs.getInt('target_kcal'), 2200);
    expect(prefs.getString('unit'), 'g');
    expect(prefs.getBool('dark_mode'), isTrue);
    expect(prefs.getDouble('target_weight'), 70.5);

    await prefs.remove('target_kcal');
    expect(prefs.getInt('target_kcal'), isNull);
  });
}
