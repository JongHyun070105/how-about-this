import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/config/theme.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/widgets/review/review_form_widgets.dart';
import 'package:review_ai/presentation/widgets/review/review_style_section.dart';

void main() {
  test('AppTheme caches light and dark ThemeData instances', () {
    expect(identical(AppTheme.light(), AppTheme.light()), isTrue);
    expect(identical(AppTheme.dark(), AppTheme.dark()), isTrue);
    expect(AppTheme.light().brightness, Brightness.light);
    expect(AppTheme.dark().brightness, Brightness.dark);
  });

  testWidgets('RatingSection and ReviewStyleSection update independently', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(children: [RatingSection(), ReviewStyleSection()]),
            ),
          ),
        ),
      ),
    );

    // Selecting a style updates only selectedReviewStyle.
    await tester.tap(find.text('간결하게'));
    await tester.pump();
    expect(container.read(reviewProvider).selectedReviewStyle, '간결하게');

    // Updating food name does not throw or disturb style/rating sections.
    container.read(reviewProvider.notifier).setFoodName('떡볶이');
    container.read(reviewProvider.notifier).setDeliveryRating(5);
    container.read(reviewProvider.notifier).setTasteRating(4);
    container.read(reviewProvider.notifier).setPortionRating(3);
    container.read(reviewProvider.notifier).setPriceRating(5);
    await tester.pump();

    final state = container.read(reviewProvider);
    expect(state.deliveryRating, 5);
    expect(state.tasteRating, 4);
    expect(state.portionRating, 3);
    expect(state.priceRating, 5);
    expect(tester.takeException(), isNull);
  });
}
