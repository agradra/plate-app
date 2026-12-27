import 'package:flutter/foundation.dart';

import '../models/daily_record.dart';
import '../models/diet_settings.dart';
import '../models/meal_entry.dart';
import '../models/meal_nutrition.dart';
import '../models/nutrient_type.dart';
import '../services/app_logger.dart';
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
  bool _usingFallbackStorage = true;
  List<MealEntry> _entries = [];
  List<MealEntry>? _unmodifiableEntriesCache;
  MealNutrition? _cachedTotalNutrition;
  Map<NutrientType, double>? _cachedNutrientTotals;
  final Set<String> _newlyAddedIds = {};
  final Map<String, DailyCalorieSummary> _dailySummaries = {};
  Map<String, DailyCalorieSummary>? _unmodifiableSummariesCache;
  final Map<String, DailyRecord> _fallbackRecords = {};
  bool _isLoading = false;
  int _seq = 0;
  int _loadSeq = 0;
  int _summarySeq = 0;
  int _settingsSyncSeq = 0;

  Map<String, DailyCalorieSummary> get dailySummaries =>
      _unmodifiableSummariesCache ??= Map.unmodifiable(_dailySummaries);

  void _invalidateTotals() {
    _unmodifiableEntriesCache = null;
    _cachedTotalNutrition = null;
    _cachedNutrientTotals = null;
  }

  void _invalidateSummariesCache() {
    _unmodifiableSummariesCache = null;
  }

  DailyCalorieSummary summaryForDate(
    String date,
    DietSettings fallbackSettings,
  ) {
    if (date == _selectedDate && !_isLoading) {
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
    _invalidateSummariesCache();
    if (_usingFallbackStorage) {
      _fallbackRecords[_selectedDate] = DailyRecord(
        date: _selectedDate,
        settingsSnapshot: _activeSettings,
        entries: List<MealEntry>.from(_entries),
        fromDatabase: false,
        hasPersistedSnapshot: _hasPersistedSnapshot,
      );
    }
  }

  Future<void> loadCalendarSummaries({
    String? startDate,
    String? endDate,
    required DietSettings fallbackSettings,
  }) async {
    final requestSeq = ++_summarySeq;
    final loaded = await _repository.loadDailyCalorieSummaries(
      startDate: startDate,
      endDate: endDate,
      fallbackSettings: fallbackSettings,
    );
    if (isDisposed || requestSeq != _summarySeq) return;
    if (loaded != null) {
      if (startDate == null && endDate == null) {
        _dailySummaries.clear();
      } else {
        _dailySummaries.removeWhere((date, _) {
          final afterStart =
              startDate == null || date.compareTo(startDate) >= 0;
          final beforeEnd = endDate == null || date.compareTo(endDate) <= 0;
          return afterStart && beforeEnd && !loaded.containsKey(date);
        });
      }
      _dailySummaries.addAll(loaded);
      _invalidateSummariesCache();
    }
    if (!_isLoading) {
      // 현재 열려 있는 날짜의 라이브 합계 우선 반영
      _dailySummaries[_selectedDate] = DailyCalorieSummary(
        date: _selectedDate,
        totalCalories: totalCalories,
        mealCount: _entries.length,
        settingsSnapshot: _activeSettings,
      );
      _invalidateSummariesCache();
    }
    safeNotify();
  }

  String get selectedDate => _selectedDate;
  DietSettings get activeSettings => _activeSettings;
  List<MealEntry> get entries =>
      _unmodifiableEntriesCache ??= List.unmodifiable(_entries);
  bool get isLoading => _isLoading;

  bool isNewlyAdded(String id) => _newlyAddedIds.contains(id);

  void markEntrancePlayed(String id) {
    _newlyAddedIds.remove(id);
  }

  /// 단일 순회 결과를 캐싱해 스크롤 중 반복 계산을 방지
  MealNutrition get totalNutrition {
    final cached = _cachedTotalNutrition;
    if (cached != null) return cached;
    return _cachedTotalNutrition = MealNutrition.sum(
      _entries.map((e) => e.nutrition),
    );
  }

  double get totalCalories => totalNutrition.calories;

  Map<NutrientType, double> get nutrientTotals {
    return _cachedNutrientTotals ??= Map<NutrientType, double>.unmodifiable({
      for (final type in NutrientType.values)
        type: totalNutrition.valueFor(type),
    });
  }

  Future<void> loadDate(String date, DietSettings currentSettings) async {
    final requestSeq = ++_loadSeq;
    _lastLogicalToday ??= currentSettings.resolveLogicalDate(DateTime.now());
    final isDateChanging = _selectedDate != date;
    _selectedDate = date;
    _newlyAddedIds.clear();
    if (isDateChanging) {
      _entries = [];
      _invalidateTotals();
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
        _usingFallbackStorage = false;
        _fallbackRecords.clear();
        _activeSettings = record.settingsSnapshot;
        _hasPersistedSnapshot =
            record.hasPersistedSnapshot || record.entries.isNotEmpty;
        _entries = record.entries;
      } else {
        _usingFallbackStorage = true;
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
      _invalidateTotals();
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
    _summarySeq += 1;
    _dailySummaries.clear();
    _invalidateSummariesCache();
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
      AppLogger.info('논리적 날짜 자동 전환 ($prevToday → $today)');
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
      _invalidateSummariesCache();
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
      if (isDisposed ||
          syncSeq != _settingsSyncSeq ||
          _selectedDate != prevToday) {
        return;
      }
      await loadDate(nextToday, currentSettings);
      return;
    }

    final isViewingToday = _selectedDate == nextToday;
    final wasLoadingToday = isViewingToday && _isLoading;
    if (isViewingToday || (!_hasPersistedSnapshot && _entries.isEmpty)) {
      _activeSettings = currentSettings;
      if (!_isLoading) {
        _syncSelectedSummary();
      }
      safeNotify();
    } else if (todaySummary != null || todayFallback != null) {
      safeNotify();
    }

    // 오늘 날짜에 이미 저장된 daily_records 행이 있으면 DB 스냅샷도 갱신
    await _repository.updateDailySnapshotIfExists(
      date: nextToday,
      settings: currentSettings,
    );
    if (wasLoadingToday &&
        !isDisposed &&
        syncSeq == _settingsSyncSeq &&
        _selectedDate == nextToday) {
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
    final mutationSeq = ++_loadSeq;
    final targetDate = _selectedDate;
    _isLoading = false;
    final cleanName = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    final entry = MealEntry.fromNutrition(
      id: 'meal_${now.microsecondsSinceEpoch}_$_seq',
      date: targetDate,
      name: cleanName,
      nutrition: nutrition.sanitized(),
      memo: MealNutrition.sanitizeOptionalMemo(memo),
      createdAt: now.millisecondsSinceEpoch,
    );

    final prevEntries = _entries;
    final prevSettings = _activeSettings;
    final prevPersisted = _hasPersistedSnapshot;

    _entries = [entry, ..._entries];
    _invalidateTotals();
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
    } catch (e) {
      AppLogger.error('식단 저장 실패 (롤백): $e');
      if (!isDisposed && _selectedDate == targetDate) {
        if (mutationSeq == _loadSeq) {
          _entries = prevEntries;
          _activeSettings = prevSettings;
          _hasPersistedSnapshot = prevPersisted;
        } else {
          _entries = _entries.where((item) => item.id != entry.id).toList();
        }
        _invalidateTotals();
        _newlyAddedIds.remove(entry.id);
        _syncSelectedSummary();
        safeNotify();
      }
      rethrow;
    }

    return entry;
  }

  /// 과거 기록 등에서 호출할 때 현재 시각 기준 '오늘' 논리 날짜에 식단을 추가
  Future<MealEntry> addMealToToday({
    required String name,
    required MealNutrition nutrition,
    String? memo,
    required DietSettings currentSettings,
  }) async {
    final now = DateTime.now();
    final todayDate = currentSettings.resolveLogicalDate(now);
    if (todayDate == _selectedDate) {
      return addMeal(
        name: name,
        nutrition: nutrition,
        memo: memo,
        currentSettings: currentSettings,
      );
    }

    _seq += 1;
    final cleanName = MealNutrition.sanitizeText(
      name,
      maxLength: MealNutrition.maxNameLength,
    );
    final entry = MealEntry.fromNutrition(
      id: 'meal_${now.microsecondsSinceEpoch}_$_seq',
      date: todayDate,
      name: cleanName,
      nutrition: nutrition.sanitized(),
      memo: MealNutrition.sanitizeOptionalMemo(memo),
      createdAt: now.millisecondsSinceEpoch,
    );

    final prevSummary = _dailySummaries[todayDate];
    final prevFallback = _fallbackRecords[todayDate];
    final targetSettings = prevSummary?.settingsSnapshot ?? currentSettings;

    _dailySummaries[todayDate] = DailyCalorieSummary(
      date: todayDate,
      totalCalories: (prevSummary?.totalCalories ?? 0.0) + entry.calories,
      mealCount: (prevSummary?.mealCount ?? 0) + 1,
      settingsSnapshot: targetSettings,
    );
    _invalidateSummariesCache();
    if (_usingFallbackStorage) {
      final baseEntries = prevFallback?.entries ?? const <MealEntry>[];
      _fallbackRecords[todayDate] = DailyRecord(
        date: todayDate,
        settingsSnapshot: targetSettings,
        entries: [entry, ...baseEntries],
        fromDatabase: false,
        hasPersistedSnapshot: true,
      );
    }
    safeNotify();

    try {
      await _repository.insertMeal(
        entry: entry,
        currentSettings: targetSettings,
      );
    } catch (e) {
      AppLogger.error('오늘 식단 추가 실패 (롤백): $e');
      if (!isDisposed) {
        if (prevSummary != null) {
          _dailySummaries[todayDate] = prevSummary;
        } else {
          _dailySummaries.remove(todayDate);
        }
        if (prevFallback != null) {
          _fallbackRecords[todayDate] = prevFallback;
        } else {
          _fallbackRecords.remove(todayDate);
        }
        _invalidateSummariesCache();
        safeNotify();
      }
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
    final mutationSeq = ++_loadSeq;
    final targetDate = _selectedDate;
    _isLoading = false;
    final baseTime = DateTime.now();
    final created = <MealEntry>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      _seq += 1;
      // SQLite logged_at(ms) 정렬 결정성을 보장하기 위해 ms 단위로 간격 부여
      final loggedAt = baseTime.add(Duration(milliseconds: i));
      final entry = MealEntry.fromNutrition(
        id: 'meal_${loggedAt.microsecondsSinceEpoch}_$_seq',
        date: targetDate,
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
    _invalidateTotals();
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
    } catch (e) {
      AppLogger.error('다중 식단 저장 실패 (${created.length}건 롤백): $e');
      if (!isDisposed && _selectedDate == targetDate) {
        final createdIds = created.map((e) => e.id).toSet();
        if (mutationSeq == _loadSeq) {
          _entries = prevEntries;
          _activeSettings = prevSettings;
          _hasPersistedSnapshot = prevPersisted;
        } else {
          _entries =
              _entries.where((item) => !createdIds.contains(item.id)).toList();
        }
        _invalidateTotals();
        _newlyAddedIds.removeAll(createdIds);
        _syncSelectedSummary();
        safeNotify();
      }
      rethrow;
    }

    return created;
  }

  Future<MealEntry?> updateMeal({
    required String id,
    required String name,
    required MealNutrition nutrition,
    String? memo,
  }) async {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index == -1) return null;

    final mutationSeq = ++_loadSeq;
    final targetDate = _selectedDate;
    _isLoading = false;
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
    _invalidateTotals();
    _syncSelectedSummary();
    safeNotify();

    try {
      await _repository.insertMeal(
        entry: updated,
        currentSettings: _activeSettings,
      );
    } catch (e) {
      AppLogger.error('식단 수정 실패 (롤백): $e');
      if (!isDisposed && _selectedDate == targetDate) {
        if (mutationSeq == _loadSeq) {
          _entries = prevEntries;
        } else {
          final currentIndex = _entries.indexWhere((item) => item.id == id);
          if (currentIndex != -1) {
            final restored = List<MealEntry>.from(_entries);
            restored[currentIndex] = existing;
            _entries = restored;
          }
        }
        _invalidateTotals();
        _syncSelectedSummary();
        safeNotify();
      }
      rethrow;
    }
    return updated;
  }

  Future<void> deleteMeal(String id) async {
    final removedIndex = _entries.indexWhere((e) => e.id == id);
    if (removedIndex == -1) return;
    final mutationSeq = ++_loadSeq;
    final targetDate = _selectedDate;
    _isLoading = false;
    final prevEntries = _entries;
    final removed = _entries[removedIndex];
    _newlyAddedIds.remove(id);
    _entries = _entries.where((e) => e.id != id).toList();
    _invalidateTotals();
    _syncSelectedSummary();
    safeNotify();

    try {
      await _repository.deleteMeal(id);
    } catch (e) {
      AppLogger.error('식단 삭제 실패 (롤백): $e');
      if (!isDisposed && _selectedDate == targetDate) {
        if (mutationSeq == _loadSeq) {
          _entries = prevEntries;
        } else if (!_entries.any((item) => item.id == removed.id)) {
          _entries = [removed, ..._entries]
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        }
        _invalidateTotals();
        _syncSelectedSummary();
        safeNotify();
      }
      rethrow;
    }
  }
}
