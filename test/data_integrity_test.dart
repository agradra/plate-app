import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/diet/nutrient_form_grid.dart';
import 'package:plate_app/models/ai_meal_models.dart';
import 'package:plate_app/models/daily_record.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/models/favorite_folder.dart';
import 'package:plate_app/models/favorite_meal.dart';
import 'package:plate_app/models/meal_entry.dart';
import 'package:plate_app/models/meal_nutrition.dart';
import 'package:plate_app/models/nutrient_type.dart';
import 'package:plate_app/services/database_service.dart';
import 'package:plate_app/services/diet_backup_service.dart';
import 'package:plate_app/services/diet_repository.dart';
import 'package:plate_app/services/favorite_meal_repository.dart';
import 'package:plate_app/services/gemini_service.dart';
import 'package:plate_app/state/diet_log_controller.dart';
import 'package:plate_app/state/diet_settings_controller.dart';
import 'package:plate_app/state/favorite_meal_controller.dart';
import 'package:plate_app/state/gemini_settings_controller.dart';
import 'package:sqflite/sqflite.dart';

class _ThrowingDietRepository extends DietRepository {
  const _ThrowingDietRepository();

  @override
  Future<void> insertMeal({
    required MealEntry entry,
    required DietSettings currentSettings,
  }) async {
    throw StateError('db write failed');
  }

  @override
  Future<void> insertMeals({
    required List<MealEntry> entries,
    required DietSettings currentSettings,
  }) async {
    throw StateError('db batch write failed');
  }

  @override
  Future<void> deleteMeal(String id) async {
    throw StateError('db delete failed');
  }
}

class _DelayedLoadDietRepository extends DietRepository {
  _DelayedLoadDietRepository(this.loadCompleter);

  final Completer<DailyRecord> loadCompleter;

  @override
  Future<DailyRecord> loadDailyRecord({
    required String date,
    required DietSettings fallbackSettings,
  }) {
    return loadCompleter.future;
  }

  @override
  Future<void> insertMeal({
    required MealEntry entry,
    required DietSettings currentSettings,
  }) async {}
}

class _RecordingSnapshotDietRepository extends DietRepository {
  final List<({String date, DietSettings settings})> snapshotUpdates = [];

  @override
  Future<void> insertMeal({
    required MealEntry entry,
    required DietSettings currentSettings,
  }) async {}

  @override
  Future<bool> updateDailySnapshotIfExists({
    required String date,
    required DietSettings settings,
  }) async {
    snapshotUpdates.add((date: date, settings: settings));
    return true;
  }
}

class _ThrowingFavoriteRepository extends FavoriteMealRepository {
  const _ThrowingFavoriteRepository();

  @override
  Future<void> insertWithSortOrders(
    FavoriteMeal meal,
    List<FavoriteMeal> reindexed,
  ) async {
    throw StateError('fav insert failed');
  }

  @override
  Future<void> insert(FavoriteMeal meal) async {
    throw StateError('fav update failed');
  }

  @override
  Future<void> delete(String id) async {
    throw StateError('fav delete failed');
  }

  @override
  Future<void> insertFolderWithSortOrders(
    FavoriteFolder folder,
    List<FavoriteFolder> reindexed,
  ) async {
    throw StateError('folder insert failed');
  }
}

class _FakeBatch implements Batch {
  _FakeBatch(this._txn);

  final _FakeTransaction _txn;
  final List<({String table, Map<String, Object?> values})> _pending = [];

  @override
  void insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    _pending.add((table: table, values: Map<String, Object?>.from(values)));
  }

  @override
  Future<List<Object?>> commit({
    bool? exclusive,
    bool? noResult,
    bool? continueOnError,
  }) async {
    _txn.inserts.addAll(_pending);
    _pending.clear();
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTransaction implements Transaction {
  final List<({String table, Map<String, Object?> values})> inserts = [];

  @override
  Batch batch() => _FakeBatch(this);

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    return 0;
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    inserts.add((table: table, values: Map<String, Object?>.from(values)));
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDatabase implements Database {
  _FakeDatabase(this.txn);

  final _FakeTransaction txn;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action, {
    bool? exclusive,
  }) {
    return action(txn);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDatabaseService extends DatabaseService {
  _FakeDatabaseService(this.fakeDb);

  final Database fakeDb;

  @override
  Future<Database> get database async => fakeDb;
}

class _ValidGeminiService extends GeminiService {
  const _ValidGeminiService();

  @override
  Future<GeminiTestResult> testConnection({
    required String apiKey,
    required String model,
  }) async {
    return const GeminiTestResult(
      status: GeminiTestStatus.valid,
      shortMessage: '연결 성공',
      detailLog: 'ok',
    );
  }
}

void main() {
  test('MealNutrition 정제 및 ISO 날짜 유효성 검사가 비정상 값을 차단한다', () {
    const raw = MealNutrition(
      calories: double.nan,
      carbs: -12,
      sugar: double.infinity,
      protein: 15000,
      fat: 20,
      saturatedFat: -1,
      transFat: 2,
      sodium: 250000,
      cholesterol: double.negativeInfinity,
    );

    final sanitized = raw.sanitized();
    expect(sanitized.calories, 0);
    expect(sanitized.carbs, 0);
    expect(sanitized.sugar, 0);
    expect(sanitized.protein, MealNutrition.maxMacroGrams);
    expect(sanitized.fat, 20);
    expect(sanitized.saturatedFat, 0);
    expect(sanitized.transFat, 2);
    expect(sanitized.sodium, MealNutrition.maxMicroMg);
    expect(sanitized.cholesterol, 0);

    expect(
      MealNutrition.sanitizeNullableValue(double.nan),
      isNull,
    );
    expect(
      MealNutrition.sanitizeNullableValue(-5),
      isNull,
    );
    expect(
      MealNutrition.sanitizeText('  ${'가' * 120}  ', maxLength: 100).length,
      100,
    );
    expect(MealNutrition.sanitizeOptionalMemo('   '), isNull);

    expect(MealNutrition.isValidIsoDate('2026-04-12'), isTrue);
    expect(MealNutrition.isValidIsoDate('2024-02-29'), isTrue);
    expect(MealNutrition.isValidIsoDate('2025-02-29'), isFalse);
    expect(MealNutrition.isValidIsoDate('2026-13-01'), isFalse);
    expect(MealNutrition.isValidIsoDate('not-a-date'), isFalse);

    // 칼로리는 정수, 8대 영양소는 소수점 첫째 자리로 반올림 저장
    const precise = MealNutrition(
      calories: 412.6,
      carbs: 12.34,
      sugar: 3.55,
      protein: 20.06,
      fat: 0.46,
      saturatedFat: 0.14,
      transFat: 0.05,
      sodium: 123.45,
      cholesterol: 15.66,
    );
    final rounded = precise.sanitized();
    expect(rounded.calories, 413.0);
    expect(rounded.carbs, 12.3);
    expect(rounded.sugar, 3.6);
    expect(rounded.protein, 20.1);
    expect(rounded.fat, 0.5);
    expect(rounded.saturatedFat, 0.1);
    expect(rounded.transFat, 0.1);
    expect(rounded.sodium, 123.5);
    expect(rounded.cholesterol, 15.7);

    // AI JSON 파싱 시에도 칼로리는 정수, 영양소는 소수점 첫째 자리로 반올림
    final draft = AiMealDraft.fromAiJson(
      {
        'name': '테스트 음식',
        'calories': 412.6,
        'carbs': 12.34,
        'fat': 0.46,
        'sodium': 123.45,
      },
      'ai_test_1',
    );
    expect(draft.calories, 413.0);
    expect(draft.carbs, 12.3);
    expect(draft.fat, 0.5);
    expect(draft.sodium, 123.5);

    // 포매터: 칼로리는 정수만 허용, 영양소는 소수점 첫째 자리까지만 허용
    expect(
      BoundedDecimalTextInputFormatter.calories
          .formatEditUpdate(
            const TextEditingValue(text: '120'),
            const TextEditingValue(text: '120.5'),
          )
          .text,
      '120',
    );
    expect(
      BoundedDecimalTextInputFormatter.calories
          .formatEditUpdate(
            const TextEditingValue(text: '12'),
            const TextEditingValue(text: '120'),
          )
          .text,
      '120',
    );
    expect(
      BoundedDecimalTextInputFormatter.macroGrams
          .formatEditUpdate(
            const TextEditingValue(text: '0.'),
            const TextEditingValue(text: '0.5'),
          )
          .text,
      '0.5',
    );
    expect(
      BoundedDecimalTextInputFormatter.macroGrams
          .formatEditUpdate(
            const TextEditingValue(text: '0.5'),
            const TextEditingValue(text: '0.55'),
          )
          .text,
      '0.5',
    );

    // 표 포맷터: 모든 영양소에 소수점 첫째 자리 표시(정수는 .0 생략)
    expect(NutrientFormatter.formatWithUnit(NutrientType.fat, 0.5), '0.5g');
    expect(NutrientFormatter.formatWithUnit(NutrientType.carbs, 12.3), '12.3g');
    expect(NutrientFormatter.formatWithUnit(NutrientType.fat, 1.0), '1g');
    expect(
      NutrientFormatter.formatWithUnit(NutrientType.sodium, 123.5),
      '123.5mg',
    );
  });

  test('DietSettingsController.replaceSettings는 비정상 설정값을 정규화한다', () async {
    final controller = DietSettingsController();
    addTearDown(controller.dispose);

    final invalid = DietSettings(
      minCalories: 999999,
      maxCalories: 999999,
      resetHour: 99,
      resetMinute: -5,
      enabledNutrients: const {},
    );

    await controller.replaceSettings(invalid);
    final saved = controller.settings;
    expect(saved.maxCalories, DietSettings.maxCaloriesLimit);
    expect(saved.minCalories, lessThanOrEqualTo(saved.maxCalories));
    expect(saved.resetHour, 23);
    expect(saved.resetMinute, 0);
    expect(saved.enabledNutrients, DietSettings.detailedNutrients);
  });

  test('DietBackupService.importJson은 손상된 개별 레코드를 스킵하고 정상 데이터만 복원한다',
      () async {
    final txn = _FakeTransaction();
    final dbService = _FakeDatabaseService(_FakeDatabase(txn));
    const backup = DietBackupService();

    final payload = jsonEncode({
      'schemaVersion': DietBackupService.schemaVersion,
      'currentSettings': DietSettings().toJson(),
      'dailyRecords': [
        {
          'date': '2025-02-29',
          'settings_json': jsonEncode(DietSettings().toJson()),
        },
        {
          'date': '2026-04-12',
          'settings_json': jsonEncode(DietSettings().toJson()),
        },
      ],
      'mealEntries': [
        {
          'id': 'bad_date',
          'date': '2026-99-99',
          'name': '이상한 날짜',
          'calories': 100,
          'logged_at': 1712880000000,
        },
        {
          'id': 'bad_name',
          'date': '2026-04-12',
          'name': '   ',
          'calories': 100,
          'logged_at': 1712880000000,
        },
        {
          'id': 'corrupt_type',
          'date': '2026-04-12',
          'name': '손상 데이터',
          'calories': 'not-a-number',
        },
        {
          'id': 'good_meal',
          'date': '2026-04-12',
          'name': '정상 식단',
          'calories': -50,
          'protein': 25,
          'logged_at': 1712880000000,
        },
      ],
      'favoriteFolders': [
        {'id': '', 'name': '빈 아이디', 'created_at': 1712880000000},
        {'id': 'folder_1', 'name': '아침', 'created_at': 1712880000000},
      ],
      'favoriteMeals': [
        {
          'id': 'fav_bad',
          'name': '   ',
          'calories': 100,
          'created_at': 1712880000000,
        },
        {
          'id': 'fav_good',
          'name': '오트밀',
          'calories': 300,
          'folder_id': 'missing_folder',
          'created_at': 1712880000000,
        },
      ],
    });

    final result = await backup.importJson(
      payload,
      onRestoreSettings: (_) {},
      databaseService: dbService,
    );

    expect(result.success, isTrue);
    expect(result.restoredRecords, 1);
    expect(result.restoredMeals, 1);
    expect(result.restoredFolders, 1);
    expect(result.restoredFavorites, 1);

    final mealInsert =
        txn.inserts.firstWhere((e) => e.table == 'meal_entries').values;
    expect(mealInsert['id'], 'good_meal');
    expect(mealInsert['calories'], 0.0);

    final favInsert =
        txn.inserts.firstWhere((e) => e.table == 'favorite_meals').values;
    expect(favInsert['id'], 'fav_good');
    expect(favInsert['folder_id'], isNull);
  });

  test('DietLogController와 FavoriteMealController는 저장 실패 시 메모리를 롤백하고 로드 경합을 차단한다',
      () async {
    final settings = DietSettings();
    final throwingLog = DietLogController(
      initialDate: '2026-04-12',
      initialSettings: settings,
      repository: const _ThrowingDietRepository(),
    );
    addTearDown(throwingLog.dispose);

    await expectLater(
      () => throwingLog.addMeal(
        name: '실패 식단',
        nutrition: const MealNutrition(calories: 400),
        currentSettings: settings,
      ),
      throwsStateError,
    );
    expect(throwingLog.entries, isEmpty);
    expect(throwingLog.totalCalories, 0);

    await expectLater(
      () => throwingLog.addMeals(
        items: const [
          (name: '일괄 실패', nutrition: MealNutrition(calories: 300), memo: null),
        ],
        currentSettings: settings,
      ),
      throwsStateError,
    );
    expect(throwingLog.entries, isEmpty);

    // 지연된 loadDate 도중 addMeal이 발생하면 이전 loadDate 결과로 덮어쓰지 않아야 함
    final loadCompleter = Completer<DailyRecord>();
    final raceLog = DietLogController(
      initialDate: '2026-04-12',
      initialSettings: settings,
      repository: _DelayedLoadDietRepository(loadCompleter),
    );
    addTearDown(raceLog.dispose);

    final loadFuture = raceLog.loadDate('2026-04-12', settings);
    await raceLog.addMeal(
      name: '새 식단',
      nutrition: const MealNutrition(calories: 500),
      currentSettings: settings,
    );
    loadCompleter.complete(
      DailyRecord(
        date: '2026-04-12',
        settingsSnapshot: settings,
        entries: const [],
        fromDatabase: true,
      ),
    );
    await loadFuture;
    expect(raceLog.entries.length, 1);
    expect(raceLog.entries.first.name, '새 식단');

    final throwingFav = FavoriteMealController(
      repository: const _ThrowingFavoriteRepository(),
    );
    addTearDown(throwingFav.dispose);

    await expectLater(
      () => throwingFav.addFavorite(
        name: '실패 즐겨찾기',
        nutrition: const MealNutrition(calories: 250),
      ),
      throwsStateError,
    );
    expect(throwingFav.favorites, isEmpty);

    await expectLater(
      () => throwingFav.addFolder('실패 폴더'),
      throwsStateError,
    );
    expect(throwingFav.folders, isEmpty);
  });

  testWidgets('GeminiSettingsController.testConnection은 UI 토스트를 직접 발생시키지 않는다',
      (tester) async {
    PlateToast.reset();
    final controller = GeminiSettingsController(
      geminiService: const _ValidGeminiService(),
    );
    addTearDown(controller.dispose);
    addTearDown(PlateToast.reset);

    await tester.pumpWidget(
      const MaterialApp(
        builder: _buildToastHost,
        home: SizedBox.shrink(),
      ),
    );

    final result = await controller.testConnection();
    await tester.pump();
    expect(result.status, GeminiTestStatus.valid);
    expect(find.text('연결 성공'), findsNothing);
  });

  test('DietLogController.syncLiveSettings는 오늘 스냅샷을 갱신하고 과거 날짜 스냅샷은 보존한다',
      () async {
    final initialSettings = DietSettings(minCalories: 2000, maxCalories: 2000);
    final today = initialSettings.resolveLogicalDate(DateTime.now());
    final repo = _RecordingSnapshotDietRepository();
    final controller = DietLogController(
      initialDate: today,
      initialSettings: initialSettings,
      repository: repo,
    );
    addTearDown(controller.dispose);

    // 1. 오늘 식단을 이미 기록한 뒤 설정 변경 -> 오늘 스냅샷(메모리·요약·DB)이 함께 갱신됨
    await controller.addMeal(
      name: '오늘 아침',
      nutrition: const MealNutrition(calories: 400),
      currentSettings: initialSettings,
    );
    final updatedSettings =
        initialSettings.copyWith(minCalories: 2400, maxCalories: 2400);
    await controller.syncLiveSettings(updatedSettings);

    expect(controller.activeSettings.maxCalories, 2400);
    expect(
      controller.summaryForDate(today, updatedSettings).settingsSnapshot.maxCalories,
      2400,
    );
    expect(repo.snapshotUpdates.length, 1);
    expect(repo.snapshotUpdates.last.date, today);
    expect(repo.snapshotUpdates.last.settings.maxCalories, 2400);

    // 2. 과거 날짜로 이동해 식단 추가 후 설정 변경 -> 과거 날짜 스냅샷은 유지, 오늘 스냅샷만 갱신
    await controller.loadDate('2026-01-01', initialSettings);
    await controller.addMeal(
      name: '과거 식단',
      nutrition: const MealNutrition(calories: 500),
      currentSettings: initialSettings,
    );
    final updatedSettings2 =
        initialSettings.copyWith(minCalories: 1800, maxCalories: 1800);
    await controller.syncLiveSettings(updatedSettings2);

    expect(controller.activeSettings.maxCalories, 2000);
    expect(
      controller.summaryForDate(today, updatedSettings2).settingsSnapshot.maxCalories,
      1800,
    );
    expect(repo.snapshotUpdates.length, 2);
    expect(repo.snapshotUpdates.last.date, today);
    expect(repo.snapshotUpdates.last.settings.maxCalories, 1800);
  });

  test('BoundedDecimalTextInputFormatter는 상한값·소수점 자릿수·정수 모드를 실시간으로 제한한다', () {
    final decimalFormatter = BoundedDecimalTextInputFormatter(
      maxValue: 500,
      maxDecimalPlaces: 1,
    );
    const oldVal = TextEditingValue(text: '120');

    expect(
      decimalFormatter
          .formatEditUpdate(oldVal, const TextEditingValue(text: '500'))
          .text,
      '500',
    );
    expect(
      decimalFormatter
          .formatEditUpdate(oldVal, const TextEditingValue(text: '500.1'))
          .text,
      '120',
    );
    expect(
      decimalFormatter
          .formatEditUpdate(oldVal, const TextEditingValue(text: '12.34'))
          .text,
      '120',
    );
    expect(
      decimalFormatter
          .formatEditUpdate(oldVal, const TextEditingValue(text: ''))
          .text,
      '',
    );

    final intFormatter = BoundedDecimalTextInputFormatter(
      maxValue: 100,
      maxDecimalPlaces: 0,
    );
    expect(
      intFormatter
          .formatEditUpdate(
            const TextEditingValue(text: '50'),
            const TextEditingValue(text: '50.5'),
          )
          .text,
      '50',
    );
    expect(
      intFormatter
          .formatEditUpdate(
            const TextEditingValue(text: '50'),
            const TextEditingValue(text: '101'),
          )
          .text,
      '50',
    );
  });
}

Widget _buildToastHost(BuildContext context, Widget? child) {
  return PlateToastHost(child: child!);
}
