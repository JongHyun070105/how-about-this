import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/widgets/review_selection/edit_review_dialog.dart';

void main() {
  Future<ProviderContainer> pumpDialog(
    WidgetTester tester, {
    required List<String> initialReviews,
    required int index,
    required String currentReview,
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(reviewProvider.notifier).setGeneratedReviews(initialReviews);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => EditReviewDialog(
                      index: index,
                      currentReview: currentReview,
                    ),
                  );
                },
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    return container;
  }

  group('EditReviewDialog', () {
    testWidgets('trims whitespace and updates review for a valid index', (
      tester,
    ) async {
      final container = await pumpDialog(
        tester,
        initialReviews: ['기존 리뷰 1', '기존 리뷰 2'],
        index: 1,
        currentReview: '기존 리뷰 2',
      );

      await tester.enterText(find.byType(TextField), '  수정된 맛있는 리뷰  ');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(container.read(reviewProvider).generatedReviews, [
        '기존 리뷰 1',
        '수정된 맛있는 리뷰',
      ]);
      expect(find.byType(EditReviewDialog), findsNothing);
    });

    testWidgets('rejects whitespace-only review and keeps existing reviews', (
      tester,
    ) async {
      final container = await pumpDialog(
        tester,
        initialReviews: ['기존 리뷰 1'],
        index: 0,
        currentReview: '기존 리뷰 1',
      );

      await tester.enterText(find.byType(TextField), '   \n\t  ');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(find.text('리뷰 내용은 비워둘 수 없습니다.'), findsOneWidget);
      expect(container.read(reviewProvider).generatedReviews, ['기존 리뷰 1']);
    });

    testWidgets('handles out-of-range index safely without throwing', (
      tester,
    ) async {
      final container = await pumpDialog(
        tester,
        initialReviews: ['기존 리뷰 1'],
        index: 3,
        currentReview: '기존 리뷰 4',
      );

      await tester.enterText(find.byType(TextField), '수정된 리뷰');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(container.read(reviewProvider).generatedReviews, ['기존 리뷰 1']);
      expect(find.byType(EditReviewDialog), findsNothing);
    });
  });
}
