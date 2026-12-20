import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/services/food_stats_service.dart';

ReviewHistoryEntry _entry({
  required String foodName,
  required String category,
  double taste = 4.0,
  double delivery = 4.0,
  double portion = 4.0,
  double price = 4.0,
  DateTime? createdAt,
}) {
  return ReviewHistoryEntry(
    foodName: foodName,
    category: category,
    deliveryRating: delivery,
    tasteRating: taste,
    portionRating: portion,
    priceRating: price,
    reviewStyle: '친근한',
    generatedReviews: const ['맛있어요!'],
    createdAt: createdAt ?? DateTime.now(),
  );
}

void main() {
  group('FoodStatsService', () {
    test('빈 히스토리에 대해 안전한 기본값과 요약을 반환한다', () {
      expect(FoodStatsService.getCategoryFrequency([]), isEmpty);
      expect(FoodStatsService.getTopFoods([]), isEmpty);
      expect(FoodStatsService.getRecentEntries([]), isEmpty);
      expect(FoodStatsService.getRecentStreak([]), isNull);
      expect(FoodStatsService.getAverageRatings([]), {
        'taste': 0,
        'delivery': 0,
        'portion': 0,
        'price': 0,
      });
      expect(
        FoodStatsService.generateInsightMessage([]),
        contains('첫 리뷰를 작성하시면'),
      );

      final summary = FoodStatsService.generateSummary([]);
      expect(summary['totalReviews'], 0);
      expect(summary['weeklyCount'], 0);
      expect(summary['favoriteCategory'], isNull);
      expect(summary['streak'], isNull);
    });

    test('getCategoryFrequency는 빈 카테고리를 기타로 집계하고 내림차순 정렬한다', () {
      final history = [
        _entry(foodName: '피자', category: '양식'),
        _entry(foodName: '김치찌개', category: '한식'),
        _entry(foodName: '비빔밥', category: '한식'),
        _entry(foodName: '간식', category: ''),
        _entry(foodName: '떡볶이', category: '한식'),
      ];

      final freq = FoodStatsService.getCategoryFrequency(history);
      expect(freq.keys.toList(), ['한식', '양식', '기타']);
      expect(freq['한식'], 3);
      expect(freq['양식'], 1);
      expect(freq['기타'], 1);
    });

    test('getTopFoods는 빈 음식명을 제외하고 limit 개수만큼 내림차순 반환한다', () {
      final history = [
        _entry(foodName: '', category: '한식'),
        _entry(foodName: '치킨', category: '치킨'),
        _entry(foodName: '치킨', category: '치킨'),
        _entry(foodName: '치킨', category: '치킨'),
        _entry(foodName: '피자', category: '양식'),
        _entry(foodName: '피자', category: '양식'),
        _entry(foodName: '초밥', category: '일식'),
      ];

      final top2 = FoodStatsService.getTopFoods(history, limit: 2);
      expect(top2, [
        {'foodName': '치킨', 'count': 3},
        {'foodName': '피자', 'count': 2},
      ]);
    });

    test('getRecentEntries는 지정된 최근 N일 이내 항목만 필터링한다', () {
      final now = DateTime.now();
      final history = [
        _entry(
          foodName: '오늘',
          category: '한식',
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        _entry(
          foodName: '옛날',
          category: '한식',
          createdAt: now.subtract(const Duration(days: 10)),
        ),
      ];

      final recent = FoodStatsService.getRecentEntries(history, days: 7);
      expect(recent.map((e) => e.foodName).toList(), ['오늘']);
    });

    test('getRecentStreak는 정렬되지 않은 이력에서도 최신 연속 카테고리를 계산한다', () {
      final now = DateTime.now();
      // 1건 이하 -> null
      expect(
        FoodStatsService.getRecentStreak([
          _entry(foodName: '김치찌개', category: '한식'),
        ]),
        isNull,
      );

      // 최신 2건이 다른 카테고리 -> null
      expect(
        FoodStatsService.getRecentStreak([
          _entry(
            foodName: '김치찌개',
            category: '한식',
            createdAt: now.subtract(const Duration(hours: 2)),
          ),
          _entry(foodName: '초밥', category: '일식', createdAt: now),
        ]),
        isNull,
      );

      // 무작위 순서이지만 최신 3건이 빈 카테고리('기타') 연속
      final streak = FoodStatsService.getRecentStreak([
        _entry(
          foodName: '과거',
          category: '한식',
          createdAt: now.subtract(const Duration(days: 5)),
        ),
        _entry(
          foodName: '최근2',
          category: '',
          createdAt: now.subtract(const Duration(hours: 2)),
        ),
        _entry(foodName: '최근1', category: '', createdAt: now),
        _entry(
          foodName: '최근3',
          category: '',
          createdAt: now.subtract(const Duration(hours: 4)),
        ),
      ]);
      expect(streak, {'category': '기타', 'count': 3});
    });

    test('getAverageRatings는 소수점 첫째 자리로 반올림한 평균을 반환한다', () {
      final history = [
        _entry(
          foodName: 'A',
          category: '한식',
          taste: 5.0,
          delivery: 4.0,
          portion: 3.0,
          price: 2.0,
        ),
        _entry(
          foodName: 'B',
          category: '한식',
          taste: 4.0,
          delivery: 3.0,
          portion: 3.0,
          price: 3.0,
        ),
        _entry(
          foodName: 'C',
          category: '한식',
          taste: 5.0,
          delivery: 4.0,
          portion: 4.0,
          price: 3.0,
        ),
      ];

      expect(FoodStatsService.getAverageRatings(history), {
        'taste': 4.7,
        'delivery': 3.7,
        'portion': 3.3,
        'price': 2.7,
      });
    });

    test('generateInsightMessage와 generateSummary가 조건별 메시지를 생성한다', () {
      final now = DateTime.now();
      // 낮은 평점 + 2개 카테고리(단일/3개+ 조건 불충족) + 스트릭 없음 -> 기본 폴백 메시지
      final fallbackHistory = [
        _entry(
          foodName: 'A',
          category: '한식',
          taste: 2.0,
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        _entry(foodName: 'B', category: '양식', taste: 3.0, createdAt: now),
      ];
      final fallbackMsg = FoodStatsService.generateInsightMessage(
        fallbackHistory,
      );
      expect(fallbackMsg, isNotEmpty);

      // 다양한 3개 카테고리 + 고평점 + Top 음식 3회
      final richHistory = [
        _entry(foodName: '치킨', category: '치킨', taste: 5.0, createdAt: now),
        _entry(
          foodName: '치킨',
          category: '치킨',
          taste: 5.0,
          createdAt: now.subtract(const Duration(hours: 1)),
        ),
        _entry(
          foodName: '치킨',
          category: '치킨',
          taste: 5.0,
          createdAt: now.subtract(const Duration(hours: 2)),
        ),
        _entry(
          foodName: '초밥',
          category: '일식',
          taste: 4.5,
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        _entry(
          foodName: '파스타',
          category: '양식',
          taste: 4.5,
          createdAt: now.subtract(const Duration(days: 2)),
        ),
      ];

      final summary = FoodStatsService.generateSummary(richHistory);
      expect(summary['totalReviews'], 5);
      expect(summary['weeklyCount'], 5);
      expect(summary['favoriteCategory'], '치킨');
      expect(summary['streak'], {'category': '치킨', 'count': 3});
      expect((summary['topFoods'] as List).first, {
        'foodName': '치킨',
        'count': 3,
      });
      expect(summary['insightMessage'], isA<String>());
      expect((summary['insightMessage'] as String).isNotEmpty, isTrue);
    });
  });
}
