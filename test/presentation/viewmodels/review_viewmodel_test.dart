import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart' show Mock;
import 'package:review_ai/domain/repositories/review_repository.dart';
import 'package:review_ai/domain/usecases/generate_review_usecase.dart';
import 'package:review_ai/presentation/providers/app_providers.dart';
import 'package:review_ai/presentation/providers/dependency_injection.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/viewmodels/review_viewmodel.dart';
import 'package:review_ai/services/ad_service.dart';
import 'package:review_ai/services/remote_config_service.dart';
import 'package:review_ai/services/usage_tracking_service.dart';

class _FakeReviewRepository extends Mock implements ReviewRepository {
  final bool validImage;
  int validateCalls = 0;

  _FakeReviewRepository({this.validImage = true});

  @override
  Future<bool> validateImage(File image) async {
    validateCalls++;
    return validImage;
  }
}

class _GenerateReviewUseCaseFake extends Mock implements GenerateReviewUseCase {
  final Future<List<String>> Function()? onCall;
  final _FakeReviewRepository _repo;

  _GenerateReviewUseCaseFake({this.onCall, bool validImage = true})
    : _repo = _FakeReviewRepository(validImage: validImage);

  @override
  ReviewRepository get repository => _repo;

  @override
  Future<List<String>> call({
    required String foodName,
    required double deliveryRating,
    required double tasteRating,
    required double portionRating,
    required double priceRating,
    required String reviewStyle,
    dynamic foodImage,
  }) {
    if (onCall != null) return onCall!();
    return Future.value(['좋아요']);
  }
}

class _FakeUsageTrackingService extends UsageTrackingService {
  final bool reached;
  final bool shouldThrow;
  int incrementCalls = 0;

  _FakeUsageTrackingService({this.reached = false, this.shouldThrow = false})
    : super(RemoteConfigService());

  @override
  Future<bool> hasReachedReviewLimit() async {
    if (shouldThrow) throw StateError('storage unavailable');
    return reached;
  }

  @override
  Future<bool> incrementReviewCount() async {
    incrementCalls++;
    return true;
  }
}

class _FakeAdService extends AdService {
  final bool showResult;

  _FakeAdService({this.showResult = false}) : super(autoLoad: false);

  @override
  Future<bool> showAdWithRetry({
    required Function onUserEarnedReward,
    required Function(String) onAdFailedToLoad,
  }) async {
    return showResult;
  }
}

void main() {
  testWidgets('공유 리뷰 상태가 로딩 중이면 중복 생성 요청을 무시한다', (tester) async {
    final container = ProviderContainer(
      overrides: [
        generateReviewUseCaseProvider.overrideWith(
          (ref) => _GenerateReviewUseCaseFake(),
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

    container.read(reviewProvider.notifier).setLoading(true);
    final viewModel = container.read(reviewViewModelProvider.notifier);

    await viewModel.generateReviews(buildContext!);

    expect(container.read(reviewProvider).isLoading, isTrue);
    container.dispose();
  });

  testWidgets('사용량 제한 조회 중 예외가 발생해도 isLoading이 반드시 false로 복구된다', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        generateReviewUseCaseProvider.overrideWith(
          (ref) => _GenerateReviewUseCaseFake(),
        ),
        usageTrackingServiceProvider.overrideWithValue(
          _FakeUsageTrackingService(shouldThrow: true),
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

    final notifier = container.read(reviewProvider.notifier);
    notifier.setFoodName('피자');
    notifier.setDeliveryRating(5);
    notifier.setTasteRating(5);
    notifier.setPortionRating(5);
    notifier.setPriceRating(5);

    await container
        .read(reviewViewModelProvider.notifier)
        .generateReviews(buildContext!);
    await tester.pump();

    expect(container.read(reviewProvider).isLoading, isFalse);
    container.dispose();
  });

  testWidgets('광고 시청 실패 시 프리페치된 리뷰 Future가 에러를 던져도 미처리 예외로 크래시하지 않는다', (
    tester,
  ) async {
    final prefetchCompleter = Completer<List<String>>();
    final container = ProviderContainer(
      overrides: [
        generateReviewUseCaseProvider.overrideWith(
          (ref) => _GenerateReviewUseCaseFake(
            onCall: () => prefetchCompleter.future,
          ),
        ),
        usageTrackingServiceProvider.overrideWithValue(
          _FakeUsageTrackingService(reached: false),
        ),
        adServiceProvider.overrideWith(
          (ref) => _FakeAdService(showResult: false),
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

    final notifier = container.read(reviewProvider.notifier);
    notifier.setFoodName('치킨');
    notifier.setDeliveryRating(5);
    notifier.setTasteRating(5);
    notifier.setPortionRating(5);
    notifier.setPriceRating(5);

    await container
        .read(reviewViewModelProvider.notifier)
        .generateReviews(buildContext!);

    // 광고 실패로 소비되지 않은 프리페치 Future가 이후 에러로 완료되어도 안전해야 함
    prefetchCompleter.completeError(Exception('network dropped'));
    await tester.pump();

    expect(container.read(reviewProvider).isLoading, isFalse);
    container.dispose();
  });

  testWidgets('광고 시청 중 프리페치 Future가 먼저 실패해도 미처리 예외 없이 안전하게 오류 다이얼로그를 표시한다', (
    tester,
  ) async {
    final adCompleter = Completer<bool>();
    final prefetchCompleter = Completer<List<String>>();

    final container = ProviderContainer(
      overrides: [
        generateReviewUseCaseProvider.overrideWith(
          (ref) => _GenerateReviewUseCaseFake(
            onCall: () => prefetchCompleter.future,
          ),
        ),
        usageTrackingServiceProvider.overrideWithValue(
          _FakeUsageTrackingService(reached: false),
        ),
        adServiceProvider.overrideWith(
          (ref) => _CompleterAdService(adCompleter),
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

    final notifier = container.read(reviewProvider.notifier);
    notifier.setFoodName('치킨');
    notifier.setDeliveryRating(5);
    notifier.setTasteRating(5);
    notifier.setPortionRating(5);
    notifier.setPriceRating(5);

    final genFuture = container
        .read(reviewViewModelProvider.notifier)
        .generateReviews(buildContext!);
    await tester.pump();

    // 광고 재생 중에 프리페치 Future가 먼저 실패
    prefetchCompleter.completeError(Exception('network dropped mid-ad'));
    await tester.pump();

    // 이후 광고 시청 완료
    adCompleter.complete(true);
    await genFuture;
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(container.read(reviewProvider).generatedReviews, isEmpty);
    expect(container.read(reviewProvider).isLoading, isFalse);
    container.dispose();
  });

  testWidgets('모델 오류 문자열은 실패로 거부하고 일반 문장 내 오류 단어는 정상 리뷰로 허용한다', (tester) async {
    Future<void> runCase({
      required List<String> reviews,
      required bool expectSuccess,
    }) async {
      final adCompleter = Completer<bool>();
      final usage = _FakeUsageTrackingService(reached: false);
      final container = ProviderContainer(
        overrides: [
          generateReviewUseCaseProvider.overrideWithValue(
            _GenerateReviewUseCaseFake(onCall: () async => reviews),
          ),
          usageTrackingServiceProvider.overrideWithValue(usage),
          adServiceProvider.overrideWith(
            (ref) => _CompleterAdService(adCompleter),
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

      final notifier = container.read(reviewProvider.notifier);
      notifier.setFoodName('치킨');
      notifier.setDeliveryRating(5);
      notifier.setTasteRating(5);
      notifier.setPortionRating(5);
      notifier.setPriceRating(5);

      final genFuture = container
          .read(reviewViewModelProvider.notifier)
          .generateReviews(buildContext!);
      await tester.pump();
      adCompleter.complete(true);
      await genFuture;
      await tester.pumpAndSettle();

      if (expectSuccess) {
        expect(container.read(reviewProvider).generatedReviews, reviews);
        expect(usage.incrementCalls, 1);
      } else {
        expect(container.read(reviewProvider).generatedReviews, isEmpty);
        expect(usage.incrementCalls, 0);
        expect(find.text('리뷰 생성에 실패했습니다. 다시 시도해주세요.'), findsOneWidget);
      }
      container.dispose();
    }

    await runCase(reviews: ['오류: 이미지를 처리할 수 없습니다.'], expectSuccess: false);
    await runCase(reviews: ['주문 오류 없이 따뜻하고 바삭하게 잘 왔어요!'], expectSuccess: true);
  });

  testWidgets('부적절한 이미지는 음식명이 입력되어 있어도 광고 전에 차단한다', (tester) async {
    final useCase = _GenerateReviewUseCaseFake(validImage: false);
    final adService = _FakeAdService(showResult: true);
    final container = ProviderContainer(
      overrides: [
        generateReviewUseCaseProvider.overrideWithValue(useCase),
        usageTrackingServiceProvider.overrideWithValue(
          _FakeUsageTrackingService(reached: false),
        ),
        adServiceProvider.overrideWith((ref) => adService),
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

    final notifier = container.read(reviewProvider.notifier);
    notifier.setFoodName('치킨');
    notifier.setImage(File('dummy_non_food.jpg'));
    notifier.setDeliveryRating(5);
    notifier.setTasteRating(5);
    notifier.setPortionRating(5);
    notifier.setPriceRating(5);

    await container
        .read(reviewViewModelProvider.notifier)
        .generateReviews(buildContext!);
    await tester.pumpAndSettle();

    expect(useCase._repo.validateCalls, 1);
    expect(find.text('부적절한 이미지'), findsOneWidget);
    expect(container.read(reviewProvider).isLoading, isFalse);
    container.dispose();
  });

  testWidgets('공백만 입력된 음식명은 입력 검증에서 차단한다', (tester) async {
    final container = ProviderContainer(
      overrides: [
        generateReviewUseCaseProvider.overrideWithValue(
          _GenerateReviewUseCaseFake(),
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

    final notifier = container.read(reviewProvider.notifier);
    notifier.setFoodName('   ');
    notifier.setDeliveryRating(5);
    notifier.setTasteRating(5);
    notifier.setPortionRating(5);
    notifier.setPriceRating(5);

    await container
        .read(reviewViewModelProvider.notifier)
        .generateReviews(buildContext!);
    await tester.pumpAndSettle();

    expect(find.text('입력 오류'), findsOneWidget);
    expect(container.read(reviewProvider).isLoading, isFalse);
    container.dispose();
  });
}

class _CompleterAdService extends AdService {
  final Completer<bool> _completer;

  _CompleterAdService(this._completer) : super(autoLoad: false);

  @override
  Future<bool> showAdWithRetry({
    required Function onUserEarnedReward,
    required Function(String) onAdFailedToLoad,
  }) async {
    final shown = await _completer.future;
    if (shown) onUserEarnedReward();
    return shown;
  }
}
