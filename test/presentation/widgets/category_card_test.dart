import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/providers/food_providers.dart';
import 'package:review_ai/presentation/widgets/category_card.dart';

void main() {
  testWidgets('CategoryCard renders all foodCategoriesProvider SVG assets', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final categories = container.read(foodCategoriesProvider);
    expect(categories, isNotEmpty);

    for (final category in categories) {
      final file = File(category.imageUrl);
      expect(file.existsSync(), isTrue, reason: '${category.imageUrl} missing');
      expect(
        file.lengthSync(),
        lessThan(2 * 1024 * 1024),
        reason: '${category.imageUrl} should stay under 2 MB',
      );
    }

    var tapped = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(
            children: [
              for (final category in categories)
                SizedBox(
                  width: 140,
                  height: 140,
                  child: CategoryCard(
                    category: category,
                    onTap: () => tapped = category.name,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SvgPicture), findsNWidgets(categories.length));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(categories.first.name));
    await tester.pump();
    expect(tapped, categories.first.name);
  });
}
