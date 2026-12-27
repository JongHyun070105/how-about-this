import 'package:review_ai/domain/entities/food_recommendation.dart' as domain;
import 'package:review_ai/domain/repositories/recommendation_repository.dart';
import 'package:review_ai/data/datasources/recommendation_remote_data_source.dart';
import 'package:review_ai/data/datasources/recommendation_local_data_source.dart';

class RecommendationRepositoryImpl implements RecommendationRepository {
  final RecommendationRemoteDataSource remoteDataSource;
  final RecommendationLocalDataSource localDataSource;

  RecommendationRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  @override
  Future<List<domain.FoodRecommendation>> getRecommendations({
    required String category,
    required List<String> recentFoods,
  }) async {
    // 1. 로컬 캐시 확인 (최근 먹은 음식은 제외하고 남은 캐시 재사용)
    final cached = await localDataSource.getCachedRecommendations(category);
    final recentFoodNames = recentFoods
        .map((food) => food.trim().toLowerCase())
        .where((name) => name.isNotEmpty)
        .toSet();
    final filteredCached = cached
        ?.where(
          (recommendation) => !recentFoodNames.contains(
            recommendation.name.trim().toLowerCase(),
          ),
        )
        .toList();

    if (filteredCached != null && filteredCached.isNotEmpty) {
      return filteredCached
          .map(
            (m) =>
                domain.FoodRecommendation(name: m.name, imageUrl: m.imageUrl),
          )
          .toList();
    }

    // 2. 캐시 없으면 리모트 fetch
    final remoteModels = await remoteDataSource.getFoodRecommendations(
      category: category,
      recentFoods: recentFoods,
    );

    if (remoteModels.isEmpty) {
      throw Exception('추천을 불러오지 못했습니다.');
    }

    // 3. 로컬 캐시 저장
    await localDataSource.cacheRecommendations(category, remoteModels);

    // 4. Entity로 변환하여 반환
    return remoteModels
        .map(
          (m) => domain.FoodRecommendation(name: m.name, imageUrl: m.imageUrl),
        )
        .toList();
  }
}
