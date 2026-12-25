import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/config/theme.dart';
import 'package:review_ai/data/models/food_category.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/screens/security_block_screen.dart';
import 'package:review_ai/presentation/widgets/category_card.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/user_stats_pages/category_page.dart';
import 'package:review_ai/presentation/widgets/history/history_card.dart';
import 'package:review_ai/presentation/widgets/review_selection/review_selection_widgets.dart';
import 'package:review_ai/utils/responsive.dart';

void main() {
  group('Theme and pastel foreground contrast', () {
    testWidgets(
      'ReviewActionButton uses contrasting onPrimary foreground in dark mode',
      (tester) async {
        final darkTheme = AppTheme.dark();

        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ReviewActionButton(
                      isEnabled: true,
                      responsive: Responsive(context),
                      onPressed: () {},
                    ),
                    ReviewActionButton(
                      isEnabled: false,
                      responsive: Responsive(context),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final buttons = tester
            .widgetList<ElevatedButton>(find.byType(ElevatedButton))
            .toList();
        final enabledFg = buttons[0].style?.foregroundColor?.resolve({});
        final disabledFg = buttons[1].style?.foregroundColor?.resolve({
          WidgetState.disabled,
        });

        expect(enabledFg, darkTheme.colorScheme.onPrimary);
        expect(enabledFg, isNot(darkTheme.primaryColor));
        expect(disabledFg, isNotNull);
      },
    );

    testWidgets(
      'CategoryCard computes label contrast from card color luminance',
      (tester) async {
        final lightCategory = FoodCategory(
          name: '한식',
          imageUrl: 'assets/images/default_food.svg',
          color: Colors.amber.shade100,
        );
        final darkCategory = FoodCategory(
          name: '야식',
          imageUrl: 'assets/images/default_food.svg',
          color: Colors.indigo.shade900,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: Row(
                children: [
                  SizedBox(
                    width: 140,
                    height: 140,
                    child: CategoryCard(category: lightCategory, onTap: () {}),
                  ),
                  SizedBox(
                    width: 140,
                    height: 140,
                    child: CategoryCard(category: darkCategory, onTap: () {}),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final lightLabel = tester.widget<Text>(find.text('한식'));
        final darkLabel = tester.widget<Text>(find.text('야식'));
        expect(lightLabel.style?.color, Colors.black87);
        expect(darkLabel.style?.color, Colors.white);
      },
    );

    testWidgets(
      'HistoryCard uses dark foreground on pastel category chips in dark mode',
      (tester) async {
        final entry = ReviewHistoryEntry(
          foodName: '김치찌개',
          category: '한식',
          deliveryRating: 5,
          tasteRating: 5,
          portionRating: 5,
          priceRating: 5,
          reviewStyle: '간결하게',
          generatedReviews: const ['맛있게 먹었습니다.'],
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: Scaffold(
                body: SingleChildScrollView(child: HistoryCard(entry: entry)),
              ),
            ),
          ),
        );

        final chipText = tester.widget<Text>(find.textContaining('한식'));
        expect(chipText.style?.color, Colors.black87);
      },
    );

    testWidgets(
      'CategoryPageWidget uses luminance-aware percentage text color on slices',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 400,
                child: CategoryPageWidget(
                  stats: const {
                    'categoryStats': {'한식': 3, '야식': 1},
                  },
                  categoryColorMap: {
                    '한식': Colors.amber.shade100,
                    '야식': Colors.indigo.shade900,
                  },
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        final pieChart = tester.widget<PieChart>(find.byType(PieChart));
        final sections = pieChart.data.sections;
        expect(sections, hasLength(2));
        expect(sections[0].titleStyle?.color, Colors.black87);
        expect(sections[1].titleStyle?.color, Colors.white);
      },
    );

    testWidgets(
      'SecurityBlockScreen uses dark theme surface and visible heading in dark mode',
      (tester) async {
        final darkTheme = AppTheme.dark();

        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: const SecurityBlockScreen(message: '보안 위협이 감지되었습니다.'),
          ),
        );

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        final heading = tester.widget<Text>(find.text('보안 경고'));
        expect(scaffold.backgroundColor, darkTheme.scaffoldBackgroundColor);
        expect(heading.style?.color, darkTheme.colorScheme.onSurface);
        expect(heading.style?.color, isNot(scaffold.backgroundColor));
      },
    );
  });
}
