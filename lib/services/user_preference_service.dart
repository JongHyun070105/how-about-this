import 'package:flutter/foundation.dart';
import 'package:review_ai/services/persistent_storage_service.dart';
import 'package:review_ai/core/utils/logger_service.dart';

// 사용자 선택 기록 모델
class FoodSelection {
  final String foodName;
  final String category;
  final DateTime selectedAt;
  final bool liked; // true: 좋아요, false: 싫어요

  FoodSelection({
    required this.foodName,
    required this.category,
    required this.selectedAt,
    required this.liked,
  });

  Map<String, dynamic> toJson() {
    return {
      'foodName': foodName,
      'category': category,
      'selectedAt': selectedAt.toIso8601String(),
      'liked': liked,
    };
  }

  factory FoodSelection.fromJson(Map<String, dynamic> json) {
    return FoodSelection(
      foodName: json['foodName'] as String? ?? '',
      category: json['category'] as String? ?? '',
      selectedAt: json['selectedAt'] != null
          ? DateTime.tryParse(json['selectedAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      liked: json['liked'] as bool? ?? false,
    );
  }
}

// 사용자 취향 분석 결과
class UserPreferenceAnalysis {
  final List<String> preferredFoods;
  final List<String> dislikedFoods;
  final List<String> preferredCategories;
  final Map<String, double> categoryScores; // 카테고리별 선호도 점수

  UserPreferenceAnalysis({
    required this.preferredFoods,
    required this.dislikedFoods,
    required this.preferredCategories,
    required this.categoryScores,
  });
}

class UserPreferenceService {
  static PersistentStorageService _storageService = PersistentStorageService();

  @visibleForTesting
  static void setStorageServiceForTesting(PersistentStorageService service) {
    _storageService = service;
  }

  @visibleForTesting
  static DateTime? mockCurrentTime;

  static DateTime get _now => mockCurrentTime ?? DateTime.now();

  // 메모리 캐시 변수
  static List<FoodSelection>? _cachedHistory;
  static List<String>? _cachedDislikedFoods;

  // 쓰기/변경 연산 직렬화 큐 (동시 recordFoodSelection 간 갱신 유실 방지)
  static Future<void>? _operationQueue;

  static Future<T> _runSerialized<T>(Future<T> Function() action) {
    final previous = _operationQueue;
    final future = previous == null ? action() : previous.then((_) => action());
    final tail = future.then<void>((_) {}, onError: (_) {});
    _operationQueue = tail;
    tail.whenComplete(() {
      if (identical(_operationQueue, tail)) {
        _operationQueue = null;
      }
    });
    return future;
  }

  /// 캐시 초기화
  @visibleForTesting
  static void clearCache() {
    _cachedHistory = null;
    _cachedDislikedFoods = null;
    LoggerService.d('UserPreferenceService: Cache cleared');
  }

  static const String _userPrefsFile = 'user_preferences.json';

  static const String _selectionHistoryKey = 'food_selection_history';
  static const String _dislikedFoodsKey = 'disliked_foods';
  static const int _maxHistorySize = 100; // 최대 기록 수
  static const String _reviewPromptLikeCountKey = 'review_prompt_like_count';

  // 선호도 및 분석 상수
  static const int _recentPeriodDays = 30;
  static const int _previousPeriodDays = 60;
  static const double _preferenceThreshold = 0.6;
  static const double _trendThreshold = 0.05;
  static const double _frequencyBonusWeight = 0.3;

  // 음식 선택 기록 저장
  static Future<void> recordFoodSelection({
    required String foodName,
    required String category,
    required bool liked,
  }) => _runSerialized(() async {
    final selection = FoodSelection(
      foodName: foodName,
      category: category,
      selectedAt: _now,
      liked: liked,
    );

    final history = await _getFoodSelectionHistoryUnlocked();
    history.add(selection);

    if (history.length > _maxHistorySize) {
      history.removeAt(0);
    }

    final updates = <String, dynamic>{
      _selectionHistoryKey: history.map((s) => s.toJson()).toList(),
    };

    final dislikedFoods = await _getDislikedFoodsUnlocked();
    var dislikedUpdated = false;
    if (!liked) {
      if (!dislikedFoods.contains(foodName)) {
        dislikedFoods.add(foodName);
        dislikedUpdated = true;
        updates[_dislikedFoodsKey] = dislikedFoods;
      }
    } else {
      if (dislikedFoods.remove(foodName)) {
        dislikedUpdated = true;
        updates[_dislikedFoodsKey] = dislikedFoods;
      }
      final int count =
          await _storageService.getValue<int>(
            _userPrefsFile,
            _reviewPromptLikeCountKey,
          ) ??
          0;
      updates[_reviewPromptLikeCountKey] = count + 1;
    }

    await _storageService.setValues(_userPrefsFile, updates);

    // 디스크 저장 성공 이후에만 메모리 캐시 갱신
    _cachedHistory = List<FoodSelection>.from(history);
    if (dislikedUpdated) {
      _cachedDislikedFoods = List<String>.from(dislikedFoods);
    }
  });

  // 음식 선택 기록 조회
  static Future<List<FoodSelection>> getFoodSelectionHistory() =>
      _runSerialized(_getFoodSelectionHistoryUnlocked);

  static Future<List<FoodSelection>> _getFoodSelectionHistoryUnlocked() async {
    if (_cachedHistory != null) {
      return List<FoodSelection>.from(_cachedHistory!);
    }

    final jsonList = await _storageService.getValue<List<dynamic>>(
      _userPrefsFile,
      _selectionHistoryKey,
    );

    if (jsonList == null) {
      _cachedHistory = [];
      return [];
    }

    final history = <FoodSelection>[];
    for (final item in jsonList) {
      try {
        if (item is Map<String, dynamic>) {
          history.add(FoodSelection.fromJson(item));
        }
      } catch (e) {
        LoggerService.w('손상된 선택 기록 항목 건너뜀: $e');
      }
    }
    _cachedHistory = history;
    return List<FoodSelection>.from(history);
  }

  // 싫어하는 음식 목록 조회
  static Future<List<String>> getDislikedFoods() =>
      _runSerialized(_getDislikedFoodsUnlocked);

  static Future<List<String>> _getDislikedFoodsUnlocked() async {
    if (_cachedDislikedFoods != null) {
      return List<String>.from(_cachedDislikedFoods!);
    }

    final dislikedList = await _storageService.getValue<List<dynamic>>(
      _userPrefsFile,
      _dislikedFoodsKey,
    );
    if (dislikedList == null) {
      _cachedDislikedFoods = [];
      return [];
    }

    final list = dislikedList.whereType<String>().toList();
    _cachedDislikedFoods = list;
    return List<String>.from(list);
  }

  // 싫어하는 음식에서 제거
  static Future<void> removeFromDislikedFoods(String foodName) =>
      _runSerialized(() async {
        final dislikedFoods = await _getDislikedFoodsUnlocked();
        if (!dislikedFoods.remove(foodName)) return;

        await _storageService.setValue(
          _userPrefsFile,
          _dislikedFoodsKey,
          dislikedFoods,
        );

        // 디스크 저장 성공 이후에만 메모리 캐시 갱신
        _cachedDislikedFoods = List<String>.from(dislikedFoods);
      });

  // 사용자 취향 분석
  static Future<UserPreferenceAnalysis> analyzeUserPreferences() async {
    final history = await getFoodSelectionHistory();
    final dislikedFoods = await getDislikedFoods();

    if (history.isEmpty) {
      return UserPreferenceAnalysis(
        preferredFoods: [],
        dislikedFoods: dislikedFoods,
        preferredCategories: [],
        categoryScores: {},
      );
    }

    final thirtyDaysAgo = _now.subtract(
      const Duration(days: _recentPeriodDays),
    );
    final recentHistory = history
        .where((s) => s.selectedAt.isAfter(thirtyDaysAgo))
        .toList();

    final dislikedSet = dislikedFoods.toSet();
    final likedFoods = recentHistory
        .where((s) => s.liked && !dislikedSet.contains(s.foodName))
        .map((s) => s.foodName)
        .toSet()
        .toList();

    final categoryScores = _calculateCategoryScores(recentHistory);

    final preferredCategories = categoryScores.entries
        .where((e) => e.value >= _preferenceThreshold)
        .map((e) => e.key)
        .toList();

    return UserPreferenceAnalysis(
      preferredFoods: likedFoods,
      dislikedFoods: dislikedFoods,
      preferredCategories: preferredCategories,
      categoryScores: categoryScores,
    );
  }

  static Map<String, double> _calculateCategoryScores(
    List<FoodSelection> history,
  ) {
    final categoryScores = <String, double>{};
    final categoryStats = <String, Map<String, int>>{};

    if (history.isEmpty) return {};

    for (final selection in history) {
      final category = selection.category;

      categoryStats.putIfAbsent(category, () => {'liked': 0, 'total': 0});
      categoryStats[category]!['total'] =
          categoryStats[category]!['total']! + 1;

      if (selection.liked) {
        categoryStats[category]!['liked'] =
            categoryStats[category]!['liked']! + 1;
      }
    }

    for (final entry in categoryStats.entries) {
      final category = entry.key;
      final stats = entry.value;
      final likeRatio = stats['liked']! / stats['total']!;
      final frequencyBonus =
          (stats['total']! / history.length) * _frequencyBonusWeight;

      categoryScores[category] = likeRatio + frequencyBonus;
    }
    return categoryScores;
  }

  static Future<Map<String, String>> getCategoryPreferenceTrends() async {
    final history = await getFoodSelectionHistory();

    if (history.length < 2) {
      return {};
    }

    final now = _now;
    final currentPeriodStart = now.subtract(
      const Duration(days: _recentPeriodDays),
    );
    final previousPeriodStart = now.subtract(
      const Duration(days: _previousPeriodDays),
    );

    final currentPeriodHistory = history
        .where((s) => s.selectedAt.isAfter(currentPeriodStart))
        .toList();
    final previousPeriodHistory = history
        .where(
          (s) =>
              s.selectedAt.isAfter(previousPeriodStart) &&
              s.selectedAt.isBefore(currentPeriodStart),
        )
        .toList();

    final currentScores = _calculateCategoryScores(currentPeriodHistory);
    final previousScores = _calculateCategoryScores(previousPeriodHistory);

    final trends = <String, String>{};

    for (final category in currentScores.keys) {
      final currentScore = currentScores[category]!;
      final previousScore = previousScores[category];

      if (previousScore == null) {
        trends[category] = '신규';
      } else {
        final diff = currentScore - previousScore;
        if (diff > _trendThreshold) {
          trends[category] = '상승';
        } else if (diff < -_trendThreshold) {
          trends[category] = '하락';
        } else {
          trends[category] = '유지';
        }
      }
    }

    for (final category in previousScores.keys) {
      if (!currentScores.containsKey(category)) {
        trends[category] = '하락';
      }
    }

    return trends;
  }

  static Future<bool> shouldShowReviewPromptDialog() =>
      _runSerialized(() async {
        final likeCount =
            await _storageService.getValue<int>(
              _userPrefsFile,
              _reviewPromptLikeCountKey,
            ) ??
            0;
        return likeCount > 0 && likeCount % 10 == 0;
      });

  static Future<void> recordReviewPromptDialogShown() =>
      _runSerialized(() async {
        await _storageService.setValue(
          _userPrefsFile,
          _reviewPromptLikeCountKey,
          0,
        );
      });

  /// 요일별 카테고리 선호도 분석
  /// 반환: `Map<int, Map<String, int>>` - 요일(1=월요일...7=일요일) -> 카테고리 -> 횟수
  static Future<Map<int, Map<String, int>>>
  analyzeDayOfWeekPreferences() async {
    final history = await getFoodSelectionHistory();

    // 좋아요를 누른 항목만 필터링
    final likedHistory = history.where((s) => s.liked).toList();

    if (likedHistory.isEmpty) {
      return {};
    }

    // 요일별로 그룹화 (1=월요일, 7=일요일)
    final dayOfWeekStats = <int, Map<String, int>>{};

    for (final selection in likedHistory) {
      final weekday = selection.selectedAt.weekday; // 1-7
      final category = selection.category;

      // 상관없음 카테고리는 제외
      if (category == '상관없음') continue;

      dayOfWeekStats.putIfAbsent(weekday, () => <String, int>{});
      dayOfWeekStats[weekday]![category] =
          (dayOfWeekStats[weekday]![category] ?? 0) + 1;
    }

    return dayOfWeekStats;
  }
}
