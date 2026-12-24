import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_recommendation.dart';
import 'package:review_ai/core/utils/logger_service.dart';

abstract class RecommendationLocalDataSource {
  Future<List<FoodRecommendation>?> getCachedRecommendations(String category);
  Future<void> cacheRecommendations(
    String category,
    List<FoodRecommendation> recommendations,
  );
  Future<void> clearCache(String category);
}

class RecommendationLocalDataSourceImpl
    implements RecommendationLocalDataSource {
  static const String _cacheKeyPrefix = 'recommendation_cache_';
  static const Duration _cacheExpiration = Duration(hours: 1);

  final Future<SharedPreferences> Function() _prefsProvider;

  RecommendationLocalDataSourceImpl({
    Future<SharedPreferences> Function()? prefsProvider,
  }) : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  @override
  Future<List<FoodRecommendation>?> getCachedRecommendations(
    String category,
  ) async {
    try {
      final prefs = await _prefsProvider();
      final key = '$_cacheKeyPrefix$category';

      final encodedData = prefs.getString(key);
      final expiryTimeStr = prefs.getString('${key}_expiry');

      if (encodedData == null || expiryTimeStr == null) {
        if (encodedData != null || expiryTimeStr != null) {
          await clearCache(category);
        }
        return null;
      }

      final now = DateTime.now();
      final expiryTime = DateTime.parse(expiryTimeStr);
      if (now.isAfter(expiryTime) ||
          expiryTime.difference(now) > _cacheExpiration) {
        await clearCache(category);
        return null;
      }

      final decoded = jsonDecode(encodedData);
      if (decoded is Map<String, dynamic> &&
          decoded['category'] == category &&
          decoded['data'] is List) {
        final dataList = decoded['data'] as List;
        if (dataList.isEmpty) {
          await clearCache(category);
          return null;
        }
        return dataList
            .map((item) => FoodRecommendation.fromJson(item))
            .toList();
      }
      await clearCache(category);
      return null;
    } catch (e, stack) {
      LoggerService.e('Error reading cached recommendations', e, stack);
      await clearCache(category);
      return null;
    }
  }

  @override
  Future<void> cacheRecommendations(
    String category,
    List<FoodRecommendation> recommendations,
  ) async {
    if (recommendations.isEmpty) return;

    try {
      final prefs = await _prefsProvider();
      final key = '$_cacheKeyPrefix$category';

      final cacheData = {
        'category': category,
        'data': recommendations.map((e) => e.toJson()).toList(),
        'cachedAt': DateTime.now().toIso8601String(),
      };

      final encodedData = jsonEncode(cacheData);
      final expirationTime = DateTime.now()
          .add(_cacheExpiration)
          .toIso8601String();

      await prefs.setString(key, encodedData);
      await prefs.setString('${key}_expiry', expirationTime);
    } catch (e, stack) {
      LoggerService.e('Error caching recommendations', e, stack);
    }
  }

  @override
  Future<void> clearCache(String category) async {
    try {
      final prefs = await _prefsProvider();
      final key = '$_cacheKeyPrefix$category';
      await prefs.remove(key);
      await prefs.remove('${key}_expiry');
    } catch (e) {
      LoggerService.w('Error clearing recommendation cache: $e');
    }
  }
}
