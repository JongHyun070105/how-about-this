import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart' show Mock;
import 'package:review_ai/data/models/food_category.dart';
import 'package:review_ai/domain/entities/food_recommendation.dart' as domain;
import 'package:review_ai/domain/repositories/recommendation_repository.dart';
import 'package:review_ai/domain/usecases/get_recommendations_usecase.dart';
import 'package:review_ai/presentation/providers/app_providers.dart';
import 'package:review_ai/presentation/providers/dependency_injection.dart';
import 'package:review_ai/presentation/viewmodels/today_recommendation_viewmodel.dart';
import 'package:review_ai/services/app_review_service.dart';
import 'package:review_ai/services/persistent_storage_service.dart';
import 'package:review_ai/services/remote_config_service.dart';
import 'package:review_ai/services/usage_tracking_service.dart';
import 'package:review_ai/services/user_preference_service.dart';
import 'package:review_ai/utils/network_utils.dart';

class _InMemoryStorage extends PersistentStorageService {
  final Map<String, dynamic> store = {};

  @override
  Future<T?> getValue<T>(
    String fileName,
    String key, {
    bool throwOnError = false,
  }) async => store['$fileName:$key'] as T?;

  @override
  Future<void> setValue<T>(String fileName, String key, T value) async {
    store['$fileName:$key'] = value;
  }

  @override
  Future<void> setValues(String fileName, Map<String, dynamic> updates) async {
    for (final entry in updates.entries) {
      store['$fileName:${entry.key}'] = entry.value;
    }
  }
}

class _CapturingRepository implements RecommendationRepository {
  List<String>? capturedRecentFoods;
  final Completer<List<domain.FoodRecommendation>>? gate;

  _CapturingRepository({this.gate});

  @override
  Future<List<domain.FoodRecommendation>> getRecommendations({
    required String category,
    required List<String> recentFoods,
  }) async {
    capturedRecentFoods = recentFoods;
    if (gate != null) return gate!.future;
    return const [domain.FoodRecommendation(name: '갈비탕', imageUrl: '')];
  }
}

class _FakeUsageService extends UsageTrackingService {
  int usedCount;
  final int maxCount;

  _FakeUsageService({this.usedCount = 0, this.maxCount = 40})
    : super(RemoteConfigService());

  @override
  Future<bool> hasReachedTotalRecommendationLimit() async =>
      usedCount >= maxCount;

  @override
  Future<bool> incrementTotalRecommendationCount() async {
    if (usedCount >= maxCount) return false;
    usedCount++;
    return true;
  }
}

class _FakeAppReviewService extends Mock implements AppReviewService {
  @override
  Future<void> onRecommendationReceived() async {}
}

void main() {
  setUp(() {
    NetworkUtils.mockConnectivityResult = true;
  });

  tearDown(() {
    NetworkUtils.mockConnectivityResult = null;
  });
  testWidgets('최근 7일 음식 목록을 중복 제거해 전달하고 dispose 후에도 예외 없이 종료된다', (
    tester,
  ) async {
    final storage = _InMemoryStorage();
    final now = DateTime.now();
    storage.store['user_preferences.json:food_selection_history'] = [
      {
        'foodName': '김치찌개',
        'category': '한식',
        'selectedAt': now.subtract(const Duration(days: 1)).toIso8601String(),
        'liked': true,
      },
      {
        'foodName': '김치찌개',
        'category': '한식',
        'selectedAt': now.subtract(const Duration(days: 2)).toIso8601String(),
        'liked': true,
      },
    ];
    UserPreferenceService.setStorageServiceForTesting(storage);
    UserPreferenceService.clearCache();

    final repo = _CapturingRepository();
    final container = ProviderContainer(
      overrides: [
        usageTrackingServiceProvider.overrideWithValue(_FakeUsageService()),
        appReviewServiceProvider.overrideWithValue(_FakeAppReviewService()),
        getRecommendationsUseCaseProvider.overrideWithValue(
          GetRecommendationsUseCase(repo),
        ),
      ],
    );
    BuildContext? buildContext;
    var dialogShown = false;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              buildContext = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );

    const category = FoodCategory(
      name: '한식',
      imageUrl: 'assets/images/categories/korean.svg',
      color: Colors.red,
    );

    await container
        .read(todayRecommendationViewModelProvider.notifier)
        .handleCategoryTap(buildContext!, category, (
          ctx, {
          required category,
          required foods,
          required color,
        }) {
          dialogShown = true;
        });

    expect(dialogShown, isTrue);
    expect(repo.capturedRecentFoods, ['김치찌개']);
    expect(container.read(todayRecommendationViewModelProvider), isFalse);
    container.dispose();
  });

  testWidgets('추천 요청 중 ViewModel이 dispose 되어도 finally에서 예외가 발생하지 않는다', (
    tester,
  ) async {
    UserPreferenceService.setStorageServiceForTesting(_InMemoryStorage());
    UserPreferenceService.clearCache();

    final gate = Completer<List<domain.FoodRecommendation>>();
    final repo = _CapturingRepository(gate: gate);
    final container = ProviderContainer(
      overrides: [
        usageTrackingServiceProvider.overrideWithValue(_FakeUsageService()),
        appReviewServiceProvider.overrideWithValue(_FakeAppReviewService()),
        getRecommendationsUseCaseProvider.overrideWithValue(
          GetRecommendationsUseCase(repo),
        ),
      ],
    );
    BuildContext? buildContext;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              buildContext = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );

    const category = FoodCategory(
      name: '한식',
      imageUrl: 'assets/images/categories/korean.svg',
      color: Colors.red,
    );

    final tapFuture = container
        .read(todayRecommendationViewModelProvider.notifier)
        .handleCategoryTap(
          buildContext!,
          category,
          (ctx, {required category, required foods, required color}) {},
        );

    await tester.pump();
    container.dispose();
    gate.complete(const [domain.FoodRecommendation(name: '갈비탕', imageUrl: '')]);
    await expectLater(tapFuture, completes);
  });

  testWidgets('마지막 남은 일일 추천 횟수에서도 정상 추천 후 카운트가 1회만 증가한다', (tester) async {
    UserPreferenceService.setStorageServiceForTesting(_InMemoryStorage());
    UserPreferenceService.clearCache();

    final usage = _FakeUsageService(usedCount: 39, maxCount: 40);
    final repo = _CapturingRepository();
    final container = ProviderContainer(
      overrides: [
        usageTrackingServiceProvider.overrideWithValue(usage),
        appReviewServiceProvider.overrideWithValue(_FakeAppReviewService()),
        getRecommendationsUseCaseProvider.overrideWithValue(
          GetRecommendationsUseCase(repo),
        ),
      ],
    );
    BuildContext? buildContext;
    var dialogShown = false;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              buildContext = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );

    const category = FoodCategory(
      name: '한식',
      imageUrl: 'assets/images/categories/korean.svg',
      color: Colors.red,
    );

    await container
        .read(todayRecommendationViewModelProvider.notifier)
        .handleCategoryTap(buildContext!, category, (
          ctx, {
          required category,
          required foods,
          required color,
        }) {
          dialogShown = true;
        });

    expect(dialogShown, isTrue);
    expect(usage.usedCount, 40);
    container.dispose();
  });

  testWidgets('화면이 언마운트된 후 추천 결과가 도착하면 쿼터를 소모하지 않고 중단한다', (tester) async {
    UserPreferenceService.setStorageServiceForTesting(_InMemoryStorage());
    UserPreferenceService.clearCache();

    final gate = Completer<List<domain.FoodRecommendation>>();
    final usage = _FakeUsageService(usedCount: 0, maxCount: 40);
    final repo = _CapturingRepository(gate: gate);
    final container = ProviderContainer(
      overrides: [
        usageTrackingServiceProvider.overrideWithValue(usage),
        appReviewServiceProvider.overrideWithValue(_FakeAppReviewService()),
        getRecommendationsUseCaseProvider.overrideWithValue(
          GetRecommendationsUseCase(repo),
        ),
      ],
    );
    BuildContext? buildContext;
    var dialogShown = false;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              buildContext = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );

    const category = FoodCategory(
      name: '한식',
      imageUrl: 'assets/images/categories/korean.svg',
      color: Colors.red,
    );

    final tapFuture = container
        .read(todayRecommendationViewModelProvider.notifier)
        .handleCategoryTap(buildContext!, category, (
          ctx, {
          required category,
          required foods,
          required color,
        }) {
          dialogShown = true;
        });

    await tester.pump();
    // 사용자가 화면을 이탈해 위젯 트리가 언마운트됨
    await tester.pumpWidget(const SizedBox.shrink());

    gate.complete(const [domain.FoodRecommendation(name: '갈비탕', imageUrl: '')]);
    await tapFuture;

    expect(dialogShown, isFalse);
    expect(usage.usedCount, 0);
    expect(container.read(todayRecommendationViewModelProvider), isFalse);
    container.dispose();
  });

  testWidgets('추천 다이얼로그가 열려 있는 동안 로딩 상태를 유지하고 닫힌 뒤에 인앱 리뷰를 트리거한다', (
    tester,
  ) async {
    UserPreferenceService.setStorageServiceForTesting(_InMemoryStorage());
    UserPreferenceService.clearCache();

    final dialogCompleter = Completer<void>();
    var reviewPromptCalls = 0;
    final repo = _CapturingRepository();
    final container = ProviderContainer(
      overrides: [
        usageTrackingServiceProvider.overrideWithValue(_FakeUsageService()),
        appReviewServiceProvider.overrideWithValue(
          _CountingAppReviewService(() => reviewPromptCalls++),
        ),
        getRecommendationsUseCaseProvider.overrideWithValue(
          GetRecommendationsUseCase(repo),
        ),
      ],
    );
    BuildContext? buildContext;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              buildContext = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );

    const category = FoodCategory(
      name: '한식',
      imageUrl: 'assets/images/categories/korean.svg',
      color: Colors.red,
    );

    final tapFuture = container
        .read(todayRecommendationViewModelProvider.notifier)
        .handleCategoryTap(
          buildContext!,
          category,
          (ctx, {required category, required foods, required color}) =>
              dialogCompleter.future,
        );

    await tester.pump();
    // 다이얼로그가 닫히기 전까지는 로딩 상태 유지 + 인앱 리뷰 미호출
    expect(container.read(todayRecommendationViewModelProvider), isTrue);
    expect(reviewPromptCalls, 0);

    dialogCompleter.complete();
    await tapFuture;

    expect(reviewPromptCalls, 1);
    expect(container.read(todayRecommendationViewModelProvider), isFalse);
    container.dispose();
  });
}

class _CountingAppReviewService extends Mock implements AppReviewService {
  final VoidCallback onCalled;

  _CountingAppReviewService(this.onCalled);

  @override
  Future<void> onRecommendationReceived() async {
    onCalled();
  }
}
