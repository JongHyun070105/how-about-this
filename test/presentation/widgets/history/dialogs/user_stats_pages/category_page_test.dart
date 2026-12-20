import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/user_stats_pages/category_page.dart';

void main() {
  testWidgets(
    'CategoryPageWidget은 상관없음과 30일 이전 totalSelections를 제외한 카테고리 합계 기준으로 100% 비율을 계산한다',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 500,
              child: CategoryPageWidget(
                stats: {
                  // 과거 30일 이전 및 '상관없음' 포함 전체 횟수 10회
                  'totalSelections': 10,
                  'categoryStats': {'상관없음': 4, '한식': 3, '일식': 1},
                },
                categoryColorMap: {'한식': Colors.orange, '일식': Colors.blue},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // '상관없음'은 제외되고 한식(3/4=75%), 일식(1/4=25%)으로 합계 100% 표시되어야 함
      expect(find.text('상관없음'), findsNothing);
      expect(find.text('한식'), findsOneWidget);
      expect(find.text('일식'), findsOneWidget);
      expect(find.text('75%'), findsWidgets);
      expect(find.text('25%'), findsWidgets);
    },
  );
}
