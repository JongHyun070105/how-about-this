import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/data/models/food_recommendation.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/food_recommendation_dialog.dart';
import 'package:review_ai/presentation/widgets/history/history_card.dart';

void main() {
  group('HistoryCard 및 FoodRecommendationDialog 회귀 테스트', () {
    testWidgets('미등록 카테고리도 크래시 없이 렌더링되고 여러 리뷰 복사 시 실제 줄바꿈으로 복사된다', (
      WidgetTester tester,
    ) async {
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final entry = ReviewHistoryEntry(
        foodName: '트러플 리조또',
        category: '미등록카테고리',
        deliveryRating: 4.5,
        tasteRating: 5.0,
        portionRating: 4.0,
        priceRating: 4.0,
        reviewStyle: '친근한',
        generatedReviews: const ['첫 번째 리뷰입니다.', '두 번째 리뷰입니다.'],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(useMaterial3: true),
            home: Scaffold(
              body: SingleChildScrollView(child: HistoryCard(entry: entry)),
            ),
          ),
        ),
      );

      expect(find.text('트러플 리조또'), findsOneWidget);
      expect(find.text('🍽️ 미등록카테고리'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.copy));
      await tester.pumpAndSettle();

      expect(copiedText, '첫 번째 리뷰입니다.\n\n두 번째 리뷰입니다.');
      expect(copiedText, isNot(contains(r'\n')));
    });

    testWidgets(
      'FoodRecommendationDialog는 foods 목록이 비어 있어도 예외 없이 추천 결과를 표시한다',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: FoodRecommendationDialog(
                  category: '한식',
                  recommended: FoodRecommendation(
                    name: '김치찌개',
                    imageUrl: 'assets/images/default_food.svg',
                  ),
                  foods: [],
                  color: Colors.orange,
                  reason: '오늘 딱 어울리는 메뉴예요!',
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('김치찌개'), findsOneWidget);
        expect(find.text('오늘 딱 어울리는 메뉴예요!'), findsOneWidget);
      },
    );
  });
}
