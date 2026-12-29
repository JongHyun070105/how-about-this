import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/core/splash_helper.dart';
import 'package:review_ai/data/models/location_models.dart';
import 'package:review_ai/presentation/providers/location_providers.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/screens/onboarding_screen.dart';
import 'package:review_ai/presentation/screens/restaurant_search_screen.dart';
import 'package:review_ai/presentation/screens/review_selection_screen.dart';
import 'package:review_ai/presentation/screens/security_block_screen.dart';
import 'package:review_ai/presentation/screens/splash_screen.dart';
import 'package:review_ai/presentation/widgets/review_selection/edit_review_dialog.dart';
import 'package:review_ai/services/kakao_api_service.dart';
import 'package:review_ai/services/location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScriptedLocationService extends LocationService {
  int calls = 0;
  bool grantPermissionOnSecondCall;

  _ScriptedLocationService({this.grantPermissionOnSecondCall = false});

  @override
  Future<UserLocation?> getCurrentLocation() async {
    calls++;
    if (grantPermissionOnSecondCall && calls == 1) {
      throw const UserPermissionDeniedException('위치 권한이 필요합니다.');
    }
    return UserLocation(
      latitude: 37.5665,
      longitude: 126.9780,
      timestamp: DateTime(2026, 12, 24),
    );
  }
}

class _StubKakaoApiService extends KakaoApiService {
  final List<KakaoPlace> places;

  _StubKakaoApiService(this.places);

  @override
  Future<List<KakaoPlace>> searchRestaurants({
    required String foodName,
    required double latitude,
    required double longitude,
    String? category,
    int radius = 1000,
    int page = 1,
    int size = 15,
  }) async {
    return places;
  }

  @override
  List<KakaoPlace> filterRestaurants(
    List<KakaoPlace> restaurants, {
    String? targetCategory,
    String? foodName,
    int? maxDistance,
    double? minRating,
    List<String>? excludeCategories,
  }) => restaurants;
}

KakaoPlace _samplePlace(String id, String name) => KakaoPlace(
  id: id,
  placeName: name,
  categoryName: '음식점 > 한식',
  categoryGroupCode: 'FD6',
  categoryGroupName: '음식점',
  phone: '',
  addressName: '서울시 중구',
  roadAddressName: '서울시 중구 세종대로 1',
  x: '126.9780',
  y: '37.5665',
  placeUrl: 'https://place.map.kakao.com/$id',
  distance: '120',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OnboardingScreen theme and navigation', () {
    testWidgets('uses dark theme scaffold color and advances across pages', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final darkTheme = ThemeData.dark();

      await tester.pumpWidget(
        MaterialApp(theme: darkTheme, home: const OnboardingScreen()),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, darkTheme.scaffoldBackgroundColor);
      expect(find.text('다음'), findsOneWidget);

      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();
      expect(find.text('메뉴 추천'), findsOneWidget);

      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();
      expect(find.text('시작하기'), findsOneWidget);
    });

    testWidgets('uses light theme styling in light mode', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final lightTheme = ThemeData.light();

      await tester.pumpWidget(
        MaterialApp(theme: lightTheme, home: const OnboardingScreen()),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, lightTheme.scaffoldBackgroundColor);
      expect(find.text('AI 리뷰 작성 가이드'), findsOneWidget);
    });

    testWidgets(
      'OnboardingScreen and SecurityBlockScreen render without overflow on compact screens with large font',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(320, 568),
                textScaler: TextScaler.linear(1.8),
              ),
              child: OnboardingScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('다음'), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(320, 568),
                textScaler: TextScaler.linear(2.0),
              ),
              child: SecurityBlockScreen(
                message: '보안상의 이유로 앱을 실행할 수 없습니다. 공식 스토어에서 다시 설치해주세요.',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        expect(button.style?.backgroundColor?.resolve({}), Colors.red.shade700);
      },
    );

    testWidgets(
      'SplashScreen connection error dialog blocks Android back dismissal via PopScope',
      (tester) async {
        SplashHelper.mockCheckInternetConnectivity = () async => false;
        addTearDown(() => SplashHelper.mockCheckInternetConnectivity = null);

        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: SplashScreen())),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('네트워크 연결 오류'), findsOneWidget);

        // Simulated system back press must NOT dismiss the modal error dialog
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        await navigator.maybePop();
        await tester.pump();
        expect(find.text('네트워크 연결 오류'), findsOneWidget);

        // Explicit exit button still dismisses cleanly
        await tester.tap(find.text('앱 종료'));
        await tester.pump();
      },
    );
  });

  group('ReviewSelectionScreen back navigation', () {
    testWidgets(
      'confirms before discarding generated reviews and allows exit',
      (tester) async {
        final reviewNotifier = ReviewNotifier()
          ..setFoodName('김치찌개')
          ..setGeneratedReviews(['정말 맛있게 먹었어요!', '국물이 진하고 좋았습니다.']);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [reviewProvider.overrideWith((ref) => reviewNotifier)],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ReviewSelectionScreen(),
                          ),
                        );
                      },
                      child: const Text('열기'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('열기'));
        await tester.pumpAndSettle();
        expect(find.byType(ReviewSelectionScreen), findsOneWidget);

        // Tapping back opens confirmation dialog
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        expect(find.text('작성 화면으로 돌아갈까요?'), findsOneWidget);

        // Choosing '계속 보기' stays on screen
        await tester.tap(find.text('계속 보기'));
        await tester.pumpAndSettle();
        expect(find.byType(ReviewSelectionScreen), findsOneWidget);

        // Choosing '나가기' pops back to previous screen
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        await tester.tap(find.text('나가기'));
        await tester.pumpAndSettle();
        expect(find.byType(ReviewSelectionScreen), findsNothing);
        expect(find.text('열기'), findsOneWidget);
      },
    );

    testWidgets('pops immediately when generated reviews list is empty', (
      tester,
    ) async {
      final reviewNotifier = ReviewNotifier();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [reviewProvider.overrideWith((ref) => reviewNotifier)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ReviewSelectionScreen(),
                        ),
                      );
                    },
                    child: const Text('열기'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      expect(find.text('생성된 리뷰가 없습니다.'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.byType(ReviewSelectionScreen), findsNothing);
    });
  });

  group('RestaurantSearchScreen lifecycle resume and stale state clearing', () {
    const adsChannelName = 'plugins.flutter.io/google_mobile_ads';

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            adsChannelName,
            (_) async =>
                const StandardMethodCodec().encodeSuccessEnvelope(null),
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(adsChannelName, null);
    });

    testWidgets('retries search when app resumes from noPermission state', (
      tester,
    ) async {
      final locationService = _ScriptedLocationService(
        grantPermissionOnSecondCall: true,
      );
      final kakaoService = _StubKakaoApiService([
        _samplePlace('10', '명동 김치찌개'),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            locationServiceProvider.overrideWithValue(locationService),
            kakaoApiServiceProvider.overrideWithValue(kakaoService),
          ],
          child: const MaterialApp(
            home: RestaurantSearchScreen(foodName: '김치찌개', category: '한식'),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(locationService.calls, 1);
      expect(find.text('위치 권한 필요'), findsOneWidget);

      // Dismiss the permission dialog and simulate returning from OS settings
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(locationService.calls, 2);
      expect(find.text('명동 김치찌개'), findsOneWidget);
    });

    testWidgets(
      'does not stack duplicate permission dialogs on resume and pops screen on cancel',
      (tester) async {
        final locationService = _ScriptedLocationService(
          grantPermissionOnSecondCall: false,
        );
        // Always deny permission
        final alwaysDeniedLocation = _AlwaysDeniedLocationService();
        final kakaoService = _StubKakaoApiService(const []);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              locationServiceProvider.overrideWithValue(alwaysDeniedLocation),
              kakaoApiServiceProvider.overrideWithValue(kakaoService),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const RestaurantSearchScreen(
                            foodName: '김치찌개',
                            category: '한식',
                          ),
                        ),
                      );
                    },
                    child: const Text('검색 열기'),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(locationService.calls, 0);

        await tester.tap(find.text('검색 열기'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);

        // App resumes while permission dialog is still open -> no duplicate dialog
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(alwaysDeniedLocation.calls, 1);

        // Tapping 취소 pops dialog AND RestaurantSearchScreen cleanly
        await tester.tap(find.text('취소'));
        await tester.pumpAndSettle();
        expect(find.byType(RestaurantSearchScreen), findsNothing);
        expect(find.text('검색 열기'), findsOneWidget);
      },
    );

    testWidgets(
      'EditReviewDialog scrolls without overflow when review is multi-line and keyboard is open',
      (tester) async {
        final longReview = List.generate(
          15,
          (i) => '리뷰 줄 ${i + 1}: 맛있어요!',
        ).join('\n');
        final reviewNotifier = ReviewNotifier()
          ..setGeneratedReviews([longReview]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [reviewProvider.overrideWith((ref) => reviewNotifier)],
            child: MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 640),
                  viewInsets: EdgeInsets.only(bottom: 320),
                ),
                child: Scaffold(
                  body: EditReviewDialog(index: 0, currentReview: longReview),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('저장'), findsOneWidget);
      },
    );

    test(
      'searchRestaurants clears stale restaurants immediately on start',
      () async {
        final completer = Completer<List<KakaoPlace>>();
        final locationService = _ScriptedLocationService();
        final firstKakao = _StubKakaoApiService([_samplePlace('1', '이전 식당')]);
        final notifier = RestaurantSearchNotifier(locationService, firstKakao);
        addTearDown(notifier.dispose);

        await notifier.searchRestaurants(foodName: '치킨', category: '한식');
        expect(notifier.state.restaurants, hasLength(1));

        // Trigger a slow search and verify stale list is cleared right away
        final slowKakao = _DelayedKakaoApiService(completer);
        final notifier2 = RestaurantSearchNotifier(locationService, slowKakao)
          ..state = notifier.state;
        addTearDown(notifier2.dispose);

        final pending = notifier2.searchRestaurants(
          foodName: '초밥',
          category: '일식',
        );
        expect(notifier2.state.isLoading, isTrue);
        expect(notifier2.state.restaurants, isEmpty);

        completer.complete([_samplePlace('2', '새 초밥집')]);
        await pending;
        expect(notifier2.state.restaurants.map((p) => p.placeName), ['새 초밥집']);
      },
    );
  });
}

class _AlwaysDeniedLocationService extends LocationService {
  int calls = 0;

  @override
  Future<UserLocation?> getCurrentLocation() async {
    calls++;
    throw const UserPermissionDeniedException('위치 권한이 필요합니다.');
  }
}

class _DelayedKakaoApiService extends KakaoApiService {
  final Completer<List<KakaoPlace>> completer;

  _DelayedKakaoApiService(this.completer);

  @override
  Future<List<KakaoPlace>> searchRestaurants({
    required String foodName,
    required double latitude,
    required double longitude,
    String? category,
    int radius = 1000,
    int page = 1,
    int size = 15,
  }) => completer.future;

  @override
  List<KakaoPlace> filterRestaurants(
    List<KakaoPlace> restaurants, {
    String? targetCategory,
    String? foodName,
    int? maxDistance,
    double? minRating,
    List<String>? excludeCategories,
  }) => restaurants;
}
