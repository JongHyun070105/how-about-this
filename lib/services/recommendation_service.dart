import 'dart:math';

import 'package:review_ai/core/utils/logger_service.dart';
import 'package:review_ai/data/models/food_recommendation.dart';
import 'package:review_ai/services/weather_service.dart';
import 'user_preference_service.dart';

class RecommendationService {
  static final Random _random = Random();
  static const List<String> _defaultReasons = [
    '오늘은 이 메뉴가 유난히 맛있어 보이네요! 🤤',
    '기분 전환이 필요할 땐 이 메뉴가 딱이죠!',
    '한 번 드셔보시는 건 어때요?',
    '오늘의 행운의 메뉴입니다! 🍀',
    '탁월한 선택이 될 거예요!',
  ];

  static ({FoodRecommendation food, String reason}) pickSmartFood(
    List<FoodRecommendation> foods,
    List<String> recentFoods,
    UserPreferenceAnalysis preferences, {
    WeatherCondition? weather,
  }) {
    if (foods.isEmpty) {
      throw Exception('추천 가능한 음식이 없습니다.');
    }

    final recentFoodNames = recentFoods.toSet();
    final dislikedFoodNames = preferences.dislikedFoods.toSet();
    final preferredFoodNames = preferences.preferredFoods.toSet();

    // 1. 기본 필터링 (최근 먹은 음식, 싫어하는 음식 제외)
    List<FoodRecommendation> available = foods
        .where((f) => !recentFoodNames.contains(f.name))
        .where((f) => !dislikedFoodNames.contains(f.name))
        .toList();

    // 필터링 후 남은 음식이 없으면 단계적으로 완화
    if (available.isEmpty) {
      LoggerService.d(
        'No foods after filtering recent and disliked. Relaxing filters...',
      );
      // 1단계: 최근 음식만 제외하고 다시 시도
      available = foods
          .where((f) => !dislikedFoodNames.contains(f.name))
          .toList();

      // 2단계: 그래도 없으면 모든 필터 제거
      if (available.isEmpty) {
        LoggerService.d(
          'No foods after removing disliked filter. Using all foods.',
        );
        available = List.from(foods);
      }
    }

    // 2. 가중치 기반 추천 시스템
    // 각 음식에 가중치를 부여 (기본 1.0)
    final Map<FoodRecommendation, double> weightedFoods = {
      for (var f in available) f: 1.0,
    };

    // 2-1. 선호 음식 가중치 증가 (x 1.5)
    if (preferredFoodNames.isNotEmpty) {
      for (var f in available) {
        if (preferredFoodNames.contains(f.name)) {
          weightedFoods[f] = (weightedFoods[f] ?? 1.0) * 1.5;
        }
      }
    }

    // 2-2. 날씨 기반 가중치 증가 (x 2.0)
    if (weather != null) {
      _applyWeatherWeights(weightedFoods, weather);
    }

    // 3. 가중치에 따른 확률적 선택
    final selectedFood = _selectWeightedFood(weightedFoods, _random);

    // 4. 추천 사유 생성
    final String reason = _generateReason(
      selectedFood,
      preferredFoodNames,
      weather,
    );

    return (food: selectedFood, reason: reason);
  }

  static String _generateReason(
    FoodRecommendation food,
    Set<String> preferredFoodNames,
    WeatherCondition? weather,
  ) {
    // 1. 날씨 기반 사유 (가장 우선)
    if (weather != null) {
      if ((weather == WeatherCondition.rain ||
              weather == WeatherCondition.drizzle ||
              weather == WeatherCondition.thunderstorm) &&
          (food.name.contains('전') ||
              food.name.contains('국') ||
              food.name.contains('탕') ||
              food.name.contains('찌개') ||
              food.name.contains('우동') ||
              food.name.contains('짬뽕') ||
              food.name.contains('라면'))) {
        return '비 오는 날엔 역시 따뜻한 국물이나 전이죠! ☔';
      }
      if (weather == WeatherCondition.snow &&
          (food.name.contains('전골') ||
              food.name.contains('탕') ||
              food.name.contains('국'))) {
        return '눈 내리는 날, 몸을 녹여줄 따뜻한 요리 어때요? ❄️';
      }
      if (weather == WeatherCondition.clear &&
          (food.name.contains('냉면') ||
              food.name.contains('소바') ||
              food.name.contains('빙수') ||
              food.name.contains('아이스'))) {
        return '맑은 날씨에 시원한 메뉴가 딱이에요! ☀️';
      }
    }

    // 2. 선호 기반 사유
    if (preferredFoodNames.contains(food.name)) {
      return '평소에 좋아하시는 메뉴라 추천해봤어요! 👍';
    }

    // 3. 기본 사유 (랜덤)
    return _defaultReasons[_random.nextInt(_defaultReasons.length)];
  }

  static void _applyWeatherWeights(
    Map<FoodRecommendation, double> weightedFoods,
    WeatherCondition weather,
  ) {
    for (var entry in weightedFoods.entries) {
      final food = entry.key;
      final name = food.name;
      // final tags = food.tags; // FoodRecommendation에 tags가 있다고 가정하거나, name/category 사용

      // 비/눈/흐림/천둥번개 -> 국물, 전, 따뜻한 음식
      if (weather == WeatherCondition.rain ||
          weather == WeatherCondition.drizzle ||
          weather == WeatherCondition.thunderstorm ||
          weather == WeatherCondition.snow) {
        if (name.contains('전') || // 파전, 김치전
            name.contains('국') || // 국수, 칼국수, 해장국
            name.contains('탕') || // 갈비탕, 설렁탕
            name.contains('찌개') || // 김치찌개
            name.contains('우동') ||
            name.contains('짬뽕') ||
            name.contains('라면')) {
          weightedFoods[food] = (weightedFoods[food] ?? 1.0) * 2.0;
        }
      }
      // 맑음 (여름 가정) -> 시원한 음식 (냉면, 콩국수 등)
      // 날씨 API에서 온도가 없으므로 'Clear'일 때 일부 시원한 음식 가중치 소폭 증가
      else if (weather == WeatherCondition.clear) {
        if (name.contains('냉면') ||
            name.contains('소바') ||
            name.contains('빙수') ||
            name.contains('아이스')) {
          weightedFoods[food] = (weightedFoods[food] ?? 1.0) * 1.5;
        }
      }
    }
  }

  static FoodRecommendation _selectWeightedFood(
    Map<FoodRecommendation, double> weightedFoods,
    Random random,
  ) {
    final double totalWeight = weightedFoods.values.fold(
      0.0,
      (sum, w) => sum + w,
    );
    double randomValue = random.nextDouble() * totalWeight;

    for (var entry in weightedFoods.entries) {
      randomValue -= entry.value;
      if (randomValue <= 0) {
        return entry.key;
      }
    }
    return weightedFoods.keys.first;
  }

  static Future<Map<String, dynamic>> getUserStats() async {
    final history = await UserPreferenceService.getFoodSelectionHistory();
    final analysis = await UserPreferenceService.analyzeUserPreferences();

    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));

    int recentCount = 0;
    int likedCount = 0;
    final categoryStats = <String, int>{};
    final foodFrequency = <String, int>{};

    for (final selection in history) {
      if (selection.selectedAt.isAfter(thirtyDaysAgo)) {
        recentCount++;
        if (selection.liked) {
          likedCount++;
          categoryStats[selection.category] =
              (categoryStats[selection.category] ?? 0) + 1;
          foodFrequency[selection.foodName] =
              (foodFrequency[selection.foodName] ?? 0) + 1;
        }
      }
    }

    final topFoods = foodFrequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return {
      'totalSelections': history.length,
      'recentSelections': recentCount,
      'likedPercentage': recentCount == 0
          ? 0.0
          : (likedCount / recentCount * 100),
      'categoryStats': categoryStats,
      'topFoods': topFoods
          .take(5)
          .map((e) => {'name': e.key, 'count': e.value})
          .toList(),
      'preferredCategories': analysis.preferredCategories,
      'dislikedFoodsCount': analysis.dislikedFoods.length,
    };
  }
}
