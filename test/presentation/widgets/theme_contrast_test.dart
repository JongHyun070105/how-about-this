import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/config/theme.dart';
import 'package:review_ai/data/models/food_category.dart';
import 'package:review_ai/data/models/food_recommendation.dart';
import 'package:review_ai/data/models/location_models.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/screens/history_screen.dart';
import 'package:review_ai/presentation/screens/security_block_screen.dart';
import 'package:review_ai/presentation/widgets/category_card.dart';
import 'package:review_ai/presentation/widgets/common/animated_loading_indicator.dart';
import 'package:review_ai/presentation/widgets/common/error_widget.dart';
import 'package:review_ai/presentation/widgets/common/primary_action_button.dart';
import 'package:review_ai/presentation/widgets/delivery_app_option_list.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/food_recommendation_dialog.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/recommendation_dialog_widgets.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/user_stats_pages/category_page.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/user_stats_pages/stats_page.dart';
import 'package:review_ai/presentation/widgets/history/filter_options_sheet.dart';
import 'package:review_ai/presentation/widgets/history/food_insight_card_components.dart';
import 'package:review_ai/presentation/widgets/history/history_card.dart';
import 'package:review_ai/presentation/widgets/restaurant_search/restaurant_list_widget.dart';
import 'package:review_ai/presentation/widgets/restaurant_search/restaurant_state_widgets.dart';
import 'package:review_ai/presentation/widgets/review/image_upload_section.dart';
import 'package:review_ai/presentation/widgets/review/review_form_widgets.dart';
import 'package:review_ai/presentation/widgets/review/review_generate_button.dart';
import 'package:review_ai/presentation/widgets/review_selection/review_card_widget.dart';
import 'package:review_ai/presentation/widgets/review_selection/review_selection_widgets.dart';
import 'package:review_ai/presentation/widgets/settings/cache_clear_tile.dart';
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

    testWidgets(
      'ReviewCardWidget, CustomErrorWidget, and Restaurant widgets render with readable dark-mode contrast and no landscape overflow',
      (tester) async {
        final darkTheme = AppTheme.dark();

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: darkTheme,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 320),
                  textScaler: TextScaler.linear(1.5),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        SizedBox(
                          height: 180,
                          child: Builder(
                            builder: (context) => ReviewCardWidget(
                              review: '바삭하고 맛있었어요!',
                              isSelected: true,
                              responsive: Responsive(context),
                              textTheme: Theme.of(context).textTheme,
                              onTap: () {},
                              onEdit: () {},
                            ),
                          ),
                        ),
                        const SizedBox(
                          height: 95,
                          width: 300,
                          child: ImageUploadSection(),
                        ),
                        SizedBox(
                          height: 150,
                          child: CustomErrorWidget(
                            message: '네트워크 오류',
                            onRetry: () {},
                          ),
                        ),
                        const SizedBox(
                          height: 150,
                          child: RestaurantPermissionErrorWidget(),
                        ),
                        SizedBox(
                          height: 150,
                          child: RestaurantLocationErrorWidget(
                            message: '위치 없음',
                            onRetry: () {},
                          ),
                        ),
                        const SizedBox(
                          height: 150,
                          child: RestaurantNoResultsWidget(),
                        ),
                        SizedBox(
                          height: 220,
                          child: RestaurantListWidget(
                            restaurants: const [
                              KakaoPlace(
                                id: '1',
                                placeName: '강남 김치찌개',
                                categoryName: '음식점 > 한식',
                                phone: '02-123-4567',
                                addressName: '서울시 강남구',
                                x: '127.0',
                                y: '37.5',
                                distance: '150',
                              ),
                            ],
                            foodName: '김치찌개',
                            category: '한식',
                            onTapRestaurant: (_) {},
                          ),
                        ),
                        const SizedBox(
                          width: 240,
                          height: 360,
                          child: StatsPageWidget(
                            stats: {
                              'recentSelections': 10,
                              'likedPercentage': 80.0,
                              'topFoods': [
                                {'name': '김치찌개', 'count': 3},
                              ],
                            },
                            remainingRecommendations: 35,
                            remainingReviews: 3,
                            maxRecommendations: 40,
                            maxReviews: 5,
                            history: [],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final headerText = tester.widget<Text>(find.text('AI 생성 리뷰'));
        expect(headerText.style?.color, const Color(0xFF93C5FD));
        final errorTitle = tester.widget<Text>(find.text('오류가 발생했습니다'));
        expect(errorTitle.style?.color, darkTheme.colorScheme.onSurface);
      },
    );

    testWidgets(
      'CategoryPageWidget scales pie chart within landscape container bounds',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: SizedBox(
                width: 800,
                height: 220,
                child: CategoryPageWidget(
                  stats: const {
                    'categoryStats': {'한식': 3, '일식': 1},
                  },
                  categoryColorMap: {
                    '한식': Colors.amber.shade100,
                    '일식': Colors.blue.shade100,
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final pieChart = tester.widget<PieChart>(find.byType(PieChart));
        final maxSectionRadius = pieChart.data.sections
            .map((s) => s.radius)
            .reduce((a, b) => a > b ? a : b);
        final totalDiameter =
            2 * (pieChart.data.centerSpaceRadius + maxSectionRadius);
        expect(totalDiameter, lessThanOrEqualTo(160));
      },
    );

    testWidgets(
      'DeliveryAppOptionList scrolls inside AlertDialog without landscape overflow',
      (tester) async {
        tester.view.physicalSize = const Size(844, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? selectedApp;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AlertDialog(
                title: const Text('배달 앱 선택'),
                content: DeliveryAppOptionList(
                  onSelect: (app) => selectedApp = app,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await tester.tap(find.text('배민'));
        expect(selectedApp, 'baemin');
      },
    );

    testWidgets(
      'AnimatedLoadingIndicator handles shrinking messages and uses >= 0.6 scrim alpha',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: AnimatedLoadingIndicator(
              messages: ['첫 번째', '두 번째', '세 번째'],
              interval: Duration(milliseconds: 100),
            ),
          ),
        );

        // Advance index to 2
        await tester.pump(const Duration(milliseconds: 220));
        expect(find.text('세 번째'), findsOneWidget);

        // Shrink messages list to 1 item -> must not throw RangeError
        await tester.pumpWidget(
          const MaterialApp(
            home: AnimatedLoadingIndicator(
              messages: ['단일 메시지'],
              interval: Duration(milliseconds: 100),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('단일 메시지'), findsOneWidget);

        final barrier = tester.widget<ModalBarrier>(
          find.descendant(
            of: find.byType(AnimatedLoadingIndicator),
            matching: find.byType(ModalBarrier),
          ),
        );
        expect(barrier.color?.a, greaterThanOrEqualTo(0.6));
      },
    );

    testWidgets(
      'RouletteDisplay, RecommendationReason, PrimaryActionButton, FoodNameInputField, InsightMessage, and FilterOptionsSheet keep high contrast and large-text safety',
      (tester) async {
        final darkTheme = AppTheme.dark();
        final controller = TextEditingController(text: '김치찌개');
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: darkTheme,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(1.8),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        RouletteDisplay(
                          color: Colors.amber.shade100,
                          displayText: '비빔밥',
                          isSpinning: false,
                          scaleAnimation: const AlwaysStoppedAnimation(1.0),
                        ),
                        RouletteDisplay(
                          color: Colors.indigo.shade900,
                          displayText: '야식',
                          isSpinning: false,
                          scaleAnimation: const AlwaysStoppedAnimation(1.0),
                        ),
                        const RecommendationReason(
                          reason: '비 오는 날 따뜻하게 즐기기 좋은 국물 요리를 추천해드려요.',
                        ),
                        ReviewGenerateButton(
                          isValid: true,
                          isLoading: true,
                          onPressed: () {},
                        ),
                        PrimaryActionButton(text: '리뷰 생성하기', onPressed: () {}),
                        FoodNameInputField(
                          controller: controller,
                          isGenerating: false,
                          onAiTap: () {},
                        ),
                        FoodNameInputField(
                          controller: controller,
                          isGenerating: true,
                          onAiTap: () {},
                        ),
                        const InsightMessage(
                          message: 'AI 분석 중...',
                          isLoading: true,
                        ),
                        const SizedBox(
                          height: 420,
                          child: FilterOptionsSheet(
                            currentSortOption: HistorySortOption.latest,
                            currentRatingFilter: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);

        // RouletteDisplay luminance-aware contrast
        expect(
          tester.widget<Text>(find.text('비빔밥')).style?.color,
          Colors.black87,
        );
        expect(tester.widget<Text>(find.text('야식')).style?.color, Colors.white);

        // FoodNameInputField interactive selection enabled & loading indicator shown
        final fields = tester
            .widgetList<TextField>(find.byType(TextField))
            .toList();
        expect(fields.first.enableInteractiveSelection, isTrue);
        expect(
          find.descendant(
            of: find.byType(FoodNameInputField),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );

        // FilterOptionsSheet dark-mode selected 1-star chip uses dark amber on white
        final selectedStarIcon = tester.widget<Icon>(
          find
              .descendant(
                of: find.byType(FilterOptionsSheet),
                matching: find.byIcon(Icons.star),
              )
              .first,
        );
        expect(selectedStarIcon.color, const Color(0xFFB45309));
      },
    );

    testWidgets(
      'ReviewActionButton, HistoryCard, ReviewCardWidget, FoodRecommendationDialog, CacheClearTile, and RestaurantListWidget meet contrast, target-size, and loading requirements',
      (tester) async {
        final lightTheme = AppTheme.light();
        final entry = ReviewHistoryEntry(
          foodName: '김치찌개',
          category: '한식',
          deliveryRating: 5,
          tasteRating: 5,
          portionRating: 5,
          priceRating: 5,
          reviewStyle: '간결하게',
          generatedReviews: const ['정말 맛있어요!'],
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: lightTheme,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(1.8),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        Builder(
                          builder: (context) => Column(
                            children: [
                              ReviewActionButton(
                                isEnabled: false,
                                responsive: Responsive(context),
                                onPressed: () {},
                              ),
                              ReviewActionButton(
                                isEnabled: true,
                                isLoading: true,
                                responsive: Responsive(context),
                                onPressed: () {},
                              ),
                              SizedBox(
                                height: 220,
                                child: ReviewCardWidget(
                                  review: '매콤하고 맛있습니다.',
                                  isSelected: true,
                                  responsive: Responsive(context),
                                  textTheme: Theme.of(context).textTheme,
                                  onTap: () {},
                                  onEdit: () {},
                                ),
                              ),
                            ],
                          ),
                        ),
                        HistoryCard(entry: entry),
                        CacheClearTile(
                          cacheSize: '1.2 MB',
                          onClearPressed: () {},
                        ),
                        SizedBox(
                          height: 180,
                          child: RestaurantListWidget(
                            restaurants: const [
                              KakaoPlace(
                                id: '1',
                                placeName: '강남 김치찌개',
                                categoryName: '음식점 > 한식',
                                phone: '02-123-4567',
                                addressName: '서울시 강남구',
                                x: '127.0',
                                y: '37.5',
                                distance: '150',
                              ),
                            ],
                            foodName: '김치찌개',
                            category: '한식',
                            onTapRestaurant: (_) {},
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        // ReviewActionButton opaque disabled contrast & loading spinner
        final actionButtons = tester
            .widgetList<ElevatedButton>(find.byType(ElevatedButton))
            .toList();
        expect(
          actionButtons[0].style?.backgroundColor?.resolve({
            WidgetState.disabled,
          }),
          Colors.grey.shade700,
        );
        expect(
          actionButtons[0].style?.foregroundColor?.resolve({
            WidgetState.disabled,
          }),
          Colors.white,
        );
        expect(
          find.descendant(
            of: find.byType(ReviewActionButton),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );

        // HistoryCard light-mode style chip contrast & tooltips
        expect(
          tester.widget<Text>(find.text('간결하게')).style?.color,
          Colors.blue.shade800,
        );
        expect(find.byTooltip('리뷰 삭제'), findsOneWidget);
        expect(find.byTooltip('리뷰 복사'), findsOneWidget);

        // ReviewCardWidget >= 48x48 edit button & tooltip
        final editButtonFinder = find.byTooltip('리뷰 수정');
        expect(editButtonFinder, findsOneWidget);
        final editSize = tester.getSize(editButtonFinder);
        expect(editSize.width, greaterThanOrEqualTo(48));
        expect(editSize.height, greaterThanOrEqualTo(48));

        // CacheClearTile light-mode red.shade700 foreground
        final clearBtn = tester.widget<TextButton>(find.byType(TextButton));
        expect(
          clearBtn.style?.foregroundColor?.resolve({}),
          Colors.red.shade700,
        );

        // RestaurantListWidget distance text does not use hardcoded Colors.grey
        final distanceText = tester.widget<Text>(find.text('150m'));
        expect(distanceText.style?.color, isNot(Colors.grey));

        // FoodRecommendationDialog close button >= 48x48 with tooltip
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: FoodRecommendationDialog(
                category: '한식',
                recommended: FoodRecommendation(name: '김치찌개'),
                foods: [FoodRecommendation(name: '김치찌개')],
                color: Color(0xFFFFE0B2),
                reason: '따끈한 국물이 좋아요',
              ),
            ),
          ),
        );
        await tester.pump();
        final closeFinder = find.byTooltip('닫기');
        expect(closeFinder, findsOneWidget);
        final closeSize = tester.getSize(closeFinder);
        expect(closeSize.width, greaterThanOrEqualTo(48));
        expect(closeSize.height, greaterThanOrEqualTo(48));
      },
    );
  });
}
