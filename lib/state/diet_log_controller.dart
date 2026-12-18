import 'package:material_ui/material_ui.dart';
import '../models/daily_record.dart';
import '../models/diet_settings.dart';
import '../models/meal_entry.dart';
import '../models/meal_nutrition.dart';
import '../models/nutrient_type.dart';
import '../services/diet_repository.dart';
import 'safe_change_notifier.dart';

/// 특정 날짜의 식사 기록 목록 및 합계를 관리하는 상태 컨트롤러
class DietLogController extends ChangeNotifier with SafeChangeNotifier {
  DietLogController({
    required String initialDate,
    required DietSettings initialSettings,
    DietRepository? repository,
  })  : _selectedDate = initialDate,
        _activeSettings = initialSettings,
        _lastLogicalToday = initialSettings.resolveLogicalDate(DateTime.now()),
        _repository = repository ?? const DietRepository();

  final DietRepository _repository;

  String _selectedDate;
  String? _lastLogicalToday;
  DietSettings _activeSettings;
  bool _hasPersistedSnapshot = false;
  List<MealEntry> _entries = [];
  final Set<String> _newlyAddedIds = {};
  final Map<String, DailyCalorieSummary> _dailySummaries = {};
  final Map<String, DailyRecord> _fallbackRecords = {};
  bool _isLoading = false;
  int _seq = 0;
  int _loadSeq = 0;
  int _settingsSyncSeq = 0;

  Map<String, DailyCalorieSummary> get dailySummaries =>
      Map.unmodifiable(_dailySummaries);

  DailyCalorieSummary summaryForDate(
    String date,
    DietSettings fallbackSettings,
  ) {
    if (date == _selectedDate) {
      return DailyCalorieSummary(
        date: date,
        totalCalories: totalCalories,
        mealCount: _entries.length,
        settingsSnapshot: _activeSettings,
      );
    }
    return _dailySummaries[date] ??
        DailyCalorieSummary(
          date: date,
          totalCalories: 0.0,
          mealCount: 0,
          settingsSnapshot: fallbackSettings,
        );
  }

  void _syncSelectedSummary() {
    final summary = DailyCalorieSummary(
      date: _selectedDate,
      totalCalories: totalCalories,
      mealCount: _entries.length,
      settingsSnapshot: _activeSettings,
    );
    _dailySummaries[_selectedDate] = summary;
    _fallbackRecords[_selectedDate] = DailyRecord(
      date: _selectedDate,
      settingsSnapshot: _activeSettings,
      entries: List<MealEntry>.from(_entries),
      fromDatabase: false,
      hasPersistedSnapshot: _hasPersistedSnapshot,
    );
  }

  Future<void> loadCalendarSummaries({
    String? startDate,
    String? endDate,
    required DietSettings fallbackSettings,
  }) async {
    final loaded = await _repository.loadDailyCalorieSummaries(
      startDate: startDate,
      endDate: endDate,
      fallbackSettings: fallbackSettings,
    );
    if (isDisposed) return;
    if (loaded != null) {
      _dailySummaries.addAll(loaded);
    }
    if (!_isLoading) {
      // 현재 열려 있는 날짜의 라이브 합계 우선 반영
      _dailySummaries[_selectedDate] = DailyCalorieSummary(
        date: _selectedDate,
        totalCalories: totalCalories,
        mealCount: _entries.length,
        settingsSnapshot: _activeSettings,
      );
    }
    safeNotify();
  }

  String get selectedDate => _selectedDate;
  DietSettings get activeSettings => _activeSettings;
  List<MealEntry> get entries => List.unmodifiable(_entries);
  bool get isLoading => _isLoading;

  bool isNewlyAdded(String id) => _newlyAddedIds.contains(id);

  void markEntrancePlayed(String id) {
    _newlyAddedIds.remove(id);
  }

  /// 단일 순회로 칼로리 및 8종 영양소 합계를 계산
  MealNutrition get totalNutrition {
    var calories = 0.0;
    var carbs = 0.0;
    var sugar = 0.0;
    var protein = 0.0;
    var fat = 0.0;
    var saturatedFat = 0.0;
    var transFat = 0.0;
    var sodium = 0.0;
    var cholesterol = 0.0;
    for (final entry in _entries) {
      calories += entry.calories;
      carbs += entry.carbs;
      sugar += entry.sugar;
      protein += entry.protein;
      fat += entry.fat;
      saturatedFat += entry.saturatedFat;
      transFat += entry.transFat;
      sodium += entry.sodium;
      cholesterol += entry.cholesterol;
    }
    return MealNutrition(
      calories: calories,
      carbs: carbs,
      sugar: sugar,
      protein: protein,
      fat: fat,
      saturatedFat: saturatedFat,
      transFat: transFat,
      sodium: sodium,
      cholesterol: cholesterol,
    );
  }

  double get totalCalories => totalNutrition.calories;

  Map<NutrientType, double> get nutrientTotals {
    final totals = totalNutrition;
    return {
      for (final type in NutrientType.values) type: totals.valueFor(type),
    };
  }

  Future<void> loadDate(String date, DietSettings currentSettings) async {
    final requestSeq = ++_loadSeq;
    _lastLogicalToday ??= currentSettings.resolveLogicalDate(DateTime.now());
    final isDateChanging = _selectedDate != date;
    _selectedDate = date;
    _newlyAddedIds.clear();
    if (isDateChanging) {
      _entries = [];
      _hasPersistedSnapshot = false;
      _activeSettings = currentSettings;
    }
    _isLoading = true;
    safeNotify();

    try {
      final record = await _repository.loadDailyRecord(
        date: date,
        fallbackSettings: currentSettings,
      );

      if (isDisposed || requestSeq != _loadSeq) return;
      if (record.fromDatabase) {
        _activeSettings = record.settingsSnapshot;
        _hasPersistedSnapshot =
            record.hasPersistedSnapshot || record.entries.isNotEmpty;
        _entries = record.entries;
      } else {
        final cached = _fallbackRecords[date];
        if (cached != null) {
          _hasPersistedSnapshot =
              cached.hasPersistedSnapshot || cached.entries.isNotEmpty;
          _activeSettings = _hasPersistedSnapshot
              ? cached.settingsSnapshot
              : currentSettings;
          _entries = List<MealEntry>.from(cached.entries);
        } else {
          _hasPersistedSnapshot = false;
          _activeSettings = currentSettings;
          _entries = [];
        }
      }
      _syncSelectedSummary();
    } finally {
      if (!isDisposed && requestSeq == _loadSeq) {
        _isLoading = false;
        safeNotify();
      }
    }
  }

  /// 백업 복원 등 외부 데이터 변경 시 캐시를 비우고 날짜 기록을 다시 로드
  Future<void> resetAndReload(DietSettings latestSettings) async {
    _dailySummaries.clear();
    _fallbackRecords.clear();
    _lastLogicalToday = latestSettings.resolveLogicalDate(DateTime.now());
    await loadDate(_lastLogicalToday!, latestSettings);
    await loadCalendarSummaries(fallbackSettings: latestSettings);
  }

  /// 리셋 시각 경과로 논리적 오늘 날짜가 바뀌었으면(기존에 오늘을 보고 있던 경우만) 새 날짜 로드
  Future<void> refreshDateIfNeeded(DietSettings currentSettings) {
    final today = currentSettings.resolveLogicalDate(DateTime.now());
    final prevToday = _lastLogicalToday;
    _lastLogicalToday = today;
    if (prevToday != null && today != prevToday && _selectedDate == prevToday) {
      return loadDate(today, currentSettings);
    }
    return Future.value();
  }

  /// 설정 변경 시 오늘 날짜의 스냅샷(메모리·DB)을 함께 갱신하고,
  /// 이미 기록된 과거 날짜의 스냅샷은 그대로 보존합니다.
  Future<void> syncLiveSettings(DietSettings currentSettings) async {
    final syncSeq = ++_settingsSyncSeq;
    final nextToday = currentSettings.resolveLogicalDate(DateTime.now());
    final prevToday = _lastLogicalToday;
    _lastLogicalToday = nextToday;

    // 오늘 날짜의 캐시된 요약/폴백 기록이 있으면 설정 스냅샷 동기화
    final todaySummary = _dailySummaries[nextToday];
    if (todaySummary != null) {
      _dailySummaries[nextToday] = DailyCalorieSummary(
        date: todaySummary.date,
        totalCalories: todaySummary.totalCalories,
        mealCount: todaySummary.mealCount,
        settingsSnapshot: currentSettings,
      );
    }
    final todayFallback = _fallbackRecords[nextToday];
    if (todayFallback != null) {
      _fallbackRecords[nextToday] = DailyRecord(
        date: todayFallback.date,
        settingsSnapshot: currentSettings,
        entries: todayFallback.entries,
        fromDatabase: todayFallback.fromDatabase,
        hasPersistedSnapshot: todayFallback.hasPersistedSnapshot,
      );
    }

    if (prevToday != null &&
        nextToday != prevToday &&
        _selectedDate == prevToday) {
      await _repository.updateDailySnapshotIfExists(
        date: nextToday,
        settings: currentSettings,
      );
      if (isDisposed || syncSeq != _settingsSyncSeq) return;
      await loadDate(nextToday, currentSettings);
      return;
    }

    final isViewingToday = _selectedDate == nextToday;
    final wasLoadingToday = isViewingToday && _isLoading;
    if (isViewingToday || (!_hasPersistedSnapshot && _entries.isEmpty)) {
      _activeSettings = currentSettings;
      _syncSelectedSummary();
      safeNotify();
    } else if (todaySummary != null || todayFallback != null) {
      safeNotify();
    }

    // 오늘 날짜에 이미 저장된 daily_records 행이 있으면 DB 스냅샷도 갱신
    await _repository.updateDailySnapshotIfExists(
      date: nextToday,
      settings: currentSettings,
    );
    if (wasLoadingToday && !isDisposed && syncSeq == _settingsSyncSeq) {
      await loadDate(nextToday, currentSettings);
    }
  }

  Future<MealEntry> addMeal({
    required String name,
    required MealNutrition nutrition,
    String? memo,
    required DietSettings currentSettings,
  }) async {
    final now = DateTime.now();
    _seq += 1;
    _loadSeq += 1;
    final cleanName = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    final entry = MealEntry.fromNutrition(
      id: 'meal_${now.microsecondsSinceEpoch}_$_seq',
      date: _selectedDate,
      name: cleanName,
      nutrition: nutrition.sanitized(),
      memo: MealNutrition.sanitizeOptionalMemo(memo),
      createdAt: now.millisecondsSinceEpoch,
    );

    final prevEntries = _entries;
    final prevSettings = _activeSettings;
    final prevPersisted = _hasPersistedSnapshot;

    _entries = [entry, ..._entries];
    _newlyAddedIds.add(entry.id);
    if (!_hasPersistedSnapshot) {
      _activeSettings = currentSettings;
      _hasPersistedSnapshot = true;
    }
    _syncSelectedSummary();
    safeNotify();

    try {
      await _repository.insertMeal(
        entry: entry,
        currentSettings: _activeSettings,
      );
    } catch (_) {
      _entries = prevEntries;
      _newlyAddedIds.remove(entry.id);
      _activeSettings = prevSettings;
      _hasPersistedSnapshot = prevPersisted;
      _syncSelectedSummary();
      safeNotify();
      rethrow;
    }

    return entry;
  }

  /// 여러 식단을 순서를 유지한 채 한 번의 UI 갱신으로 추가
  Future<List<MealEntry>> addMeals({
    required List<({String name, MealNutrition nutrition, String? memo})> items,
    required DietSettings currentSettings,
  }) async {
    if (items.isEmpty) return const [];
    _loadSeq += 1;
    final baseTime = DateTime.now();
    final created = <MealEntry>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      _seq += 1;
      final loggedAt = baseTime.add(Duration(microseconds: i));
      final entry = MealEntry.fromNutrition(
        id: 'meal_${loggedAt.microsecondsSinceEpoch}_$_seq',
        date: _selectedDate,
        name: MealNutrition.sanitizeText(
          item.name,
          maxLength: MealNutrition.maxNameLength,
        ),
        nutrition: item.nutrition.sanitized(),
        memo: MealNutrition.sanitizeOptionalMemo(item.memo),
        createdAt: loggedAt.millisecondsSinceEpoch,
      );
      created.add(entry);
      _newlyAddedIds.add(entry.id);
    }

    final prevEntries = _entries;
    final prevSettings = _activeSettings;
    final prevPersisted = _hasPersistedSnapshot;

    _entries = [...created.reversed, ..._entries];
    if (!_hasPersistedSnapshot) {
      _activeSettings = currentSettings;
      _hasPersistedSnapshot = true;
    }
    _syncSelectedSummary();
    safeNotify();

    try {
      await _repository.insertMeals(
        entries: created,
        currentSettings: _activeSettings,
      );
    } catch (_) {
      _entries = prevEntries;
      for (final entry in created) {
        _newlyAddedIds.remove(entry.id);
      }
      _activeSettings = prevSettings;
      _hasPersistedSnapshot = prevPersisted;
      _syncSelectedSummary();
      safeNotify();
      rethrow;
    }

    return created;
  }

  Future<MealEntry?> updateMeal({
    required String id,
    required String name,
    required MealNutrition nutrition,
    String? memo,
    required DietSettings currentSettings,
  }) async {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index == -1) return null;

    _loadSeq += 1;
    final existing = _entries[index];
    final updated = MealEntry.fromNutrition(
      id: existing.id,
      date: existing.date,
      name: MealNutrition.sanitizeText(
        name,
        maxLength: MealNutrition.maxNameLength,
      ),
      nutrition: nutrition.sanitized(),
      memo: MealNutrition.sanitizeOptionalMemo(memo),
      createdAt: existing.createdAt,
    );

    final prevEntries = _entries;
    final next = List<MealEntry>.from(_entries);
    next[index] = updated;
    _entries = next;
    _syncSelectedSummary();
    safeNotify();

    try {
      await _repository.insertMeal(
        entry: updated,
        currentSettings: _activeSettings,
      );
    } catch (_) {
      _entries = prevEntries;
      _syncSelectedSummary();
      safeNotify();
      rethrow;
    }
    return updated;
  }

  Future<void> deleteMeal(String id) async {
    _loadSeq += 1;
    final prevEntries = _entries;
    _entries = _entries.where((e) => e.id != id).toList();
    _syncSelectedSummary();
    safeNotify();

    try {
      await _repository.deleteMeal(id);
    } catch (_) {
      _entries = prevEntries;
      _syncSelectedSummary();
      safeNotify();
      rethrow;
    }
  }
}
