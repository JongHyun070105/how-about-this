import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/screens/history_screen.dart';

class _StubReviewHistoryNotifier extends ReviewHistoryNotifier {
  _StubReviewHistoryNotifier(List<ReviewHistoryEntry> initial) : super() {
    state = initial;
  }

  @override
  Future<void> loadHistory() async {}
}

ReviewHistoryEntry _buildEntry({
  required String foodName,
  required double rating,
  required DateTime createdAt,
}) {
  return ReviewHistoryEntry(
    foodName: foodName,
    category: '한식',
    deliveryRating: rating,
    tasteRating: rating,
    portionRating: rating,
    priceRating: rating,
    reviewStyle: '친근한',
    generatedReviews: ['$foodName 리뷰입니다'],
    createdAt: createdAt,
  );
}

void main() {
  testWidgets('히스토리가 비어 있을 때 빈 상태 문구를 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reviewHistoryProvider.overrideWith(
            (_) => _StubReviewHistoryNotifier(const []),
          ),
        ],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('아직 생성된 리뷰가 없습니다.'), findsOneWidget);
  });

  testWidgets('검색어 필터링, 검색 결과 없음 안내, 칩 초기화를 정상 처리한다', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final entries = [
      _buildEntry(
        foodName: '김치찌개',
        rating: 5.0,
        createdAt: DateTime(2026, 12, 20, 12, 0),
      ),
      _buildEntry(
        foodName: 'Cheese Pizza',
        rating: 3.0,
        createdAt: DateTime(2026, 12, 19, 12, 0),
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reviewHistoryProvider.overrideWith(
            (_) => _StubReviewHistoryNotifier(entries),
          ),
        ],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('김치찌개'), findsOneWidget);
    expect(find.text('Cheese Pizza'), findsOneWidget);

    // 대소문자 무시 검색
    await tester.enterText(find.byType(TextField), 'pizza');
    await tester.pumpAndSettle();

    expect(find.text('Cheese Pizza'), findsOneWidget);
    expect(find.text('김치찌개'), findsNothing);

    // 결과 없음 상태
    await tester.enterText(find.byType(TextField), '없는메뉴');
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없습니다.'), findsOneWidget);

    // 검색 칩 삭제 버튼으로 초기화 (재진입 setState 없이 정상 복원)
    final deleteIcon = find.byIcon(Icons.cancel);
    expect(deleteIcon, findsOneWidget);
    await tester.tap(deleteIcon);
    await tester.pumpAndSettle();

    expect(find.text('김치찌개'), findsOneWidget);
    expect(find.text('Cheese Pizza'), findsOneWidget);
  });

  testWidgets('필터 시트에서 별점 필터와 정렬 옵션을 적용한다', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final entries = [
      _buildEntry(
        foodName: '오래된고평점',
        rating: 5.0,
        createdAt: DateTime(2026, 12, 10),
      ),
      _buildEntry(
        foodName: '최신저평점',
        rating: 2.5,
        createdAt: DateTime(2026, 12, 20),
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reviewHistoryProvider.overrideWith(
            (_) => _StubReviewHistoryNotifier(entries),
          ),
        ],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // 기본 정렬(최신순): 최신저평점이 오래된고평점보다 위
    expect(
      tester.getTopLeft(find.text('최신저평점')).dy,
      lessThan(tester.getTopLeft(find.text('오래된고평점')).dy),
    );

    // 필터 시트 열기
    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();

    // 별점 높은순 + 5점 필터(마지막 ChoiceChip) 선택 후 적용
    await tester.tap(find.text('별점 높은순'));
    await tester.pump();
    await tester.tap(find.byType(ChoiceChip).last);
    await tester.pump();
    await tester.tap(find.text('적용'));
    await tester.pumpAndSettle();

    expect(find.text('오래된고평점'), findsOneWidget);
    expect(find.text('최신저평점'), findsNothing);
  });
}
