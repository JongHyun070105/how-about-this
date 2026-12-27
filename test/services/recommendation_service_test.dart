import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/data/models/food_recommendation.dart';
import 'package:review_ai/services/persistent_storage_service.dart';
import 'package:review_ai/services/recommendation_service.dart';
import 'package:review_ai/services/user_preference_service.dart';

class _InMemoryStorageService extends PersistentStorageService {
  final Map<String, dynamic> store = {};

  @override
  Future<T?> getValue<T>(
    String fileName,
    String key, {
    bool throwOnError = false,
  }) async => store['$fileName:$key'] as T?;

  @override
  Future<void> setValue<T>(String fileName, String key, T value) async {
    store['$fileName:$key'] = value;
  }

  @override
  Future<void> setValues(String fileName, Map<String, dynamic> updates) async {
    for (final entry in updates.entries) {
      store['$fileName:${entry.key}'] = entry.value;
    }
  }
}

void main() {
  test(
    'pickSmartFood excludes recent and disliked foods deterministically',
    () {
      final foods = [
        const FoodRecommendation(name: '김치찌개'),
        const FoodRecommendation(name: '초밥'),
        const FoodRecommendation(name: '라멘'),
      ];

      final analysis = UserPreferenceAnalysis(
        preferredFoods: const ['라멘'],
        dislikedFoods: const ['김치찌개'],
        preferredCategories: const [],
        categoryScores: const {},
      );

      final result = RecommendationService.pickSmartFood(foods, [
        '초밥',
        '김치찌개',
        '초밥',
      ], analysis);

      expect(result.food.name, '라멘');
      expect(result.reason, isNotEmpty);
    },
  );

  test(
    'getUserStats counts only liked selections in categoryStats and foodFrequency',
    () async {
      final storage = _InMemoryStorageService();
      UserPreferenceService.setStorageServiceForTesting(storage);
      UserPreferenceService.clearCache();
      addTearDown(UserPreferenceService.clearCache);

      final now = DateTime.now().toIso8601String();
      storage.store['user_preferences.json:food_selection_history'] = [
        {
          'foodName': '김치찌개',
          'category': '한식',
          'selectedAt': now,
          'liked': true,
        },
        {'foodName': '초밥', 'category': '일식', 'selectedAt': now, 'liked': false},
        {'foodName': '라멘', 'category': '일식', 'selectedAt': now, 'liked': false},
      ];

      final stats = await RecommendationService.getUserStats();

      expect(stats['recentSelections'], 3);
      expect(stats['categoryStats'], {'한식': 1});
      expect(stats['topFoods'], [
        {'name': '김치찌개', 'count': 1},
      ]);
      expect(stats['likedPercentage'], closeTo(33.33, 0.1));
    },
  );
}
