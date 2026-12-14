import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/widgets/review_selection/review_selection_widgets.dart';
import 'package:review_ai/utils/responsive.dart';

void main() {
  group('ReviewPageIndicator', () {
    testWidgets('hides when count is zero', (tester) async {
      final controller = PageController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ReviewPageIndicator(
              controller: controller,
              count: 0,
              responsive: Responsive(context),
            ),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets('updates semantics label when page changes', (tester) async {
      final controller = PageController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  Expanded(
                    child: PageView(
                      controller: controller,
                      children: const [
                        Text('리뷰 1'),
                        Text('리뷰 2'),
                        Text('리뷰 3'),
                      ],
                    ),
                  ),
                  ReviewPageIndicator(
                    controller: controller,
                    count: 3,
                    responsive: Responsive(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('총 3개의 리뷰 중 현재 1번째 리뷰'), findsOneWidget);

      controller.jumpToPage(1);
      await tester.pump();

      expect(find.bySemanticsLabel('총 3개의 리뷰 중 현재 2번째 리뷰'), findsOneWidget);
    });
  });
}
