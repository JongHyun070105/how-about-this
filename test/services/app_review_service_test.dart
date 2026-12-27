import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:review_ai/services/app_review_service.dart';
import 'package:review_ai/services/remote_config_service.dart';

import 'app_review_service_test.mocks.dart';

@GenerateMocks([InAppReview, RemoteConfigService])
void main() {
  late MockInAppReview mockInAppReview;
  late MockRemoteConfigService mockRemoteConfigService;
  late AppReviewService appReviewService;

  setUp(() async {
    mockInAppReview = MockInAppReview();
    mockRemoteConfigService = MockRemoteConfigService();

    // SharedPreferences Mocking 및 테스트 간 격리 완화
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    // RemoteConfig 기본값 세팅
    when(
      mockRemoteConfigService.reviewTargetRecommendationCount,
    ).thenReturn(10);
    when(mockRemoteConfigService.reviewTargetGenerationCount).thenReturn(3);
    when(mockRemoteConfigService.reviewCooldownDays).thenReturn(14);

    appReviewService = AppReviewService(
      mockRemoteConfigService,
      inAppReview: mockInAppReview,
    );
  });

  group('AppReviewService 유닛 테스트', () {
    test('추천 팝업 유도 횟수 충족 시 리뷰 요청 검증', () async {
      when(mockInAppReview.isAvailable()).thenAnswer((_) async => true);
      when(mockInAppReview.requestReview()).thenAnswer((_) async => {});

      // 10회 추천에 다다르기 전까지는 requestReview 호출 안 됨
      for (int i = 0; i < 9; i++) {
        await appReviewService.onRecommendationReceived();
      }
      verifyNever(mockInAppReview.requestReview());

      // 10회 도달 시 requestReview 호출 및 기록 카운트 리셋 검증
      await appReviewService.onRecommendationReceived();
      verify(mockInAppReview.requestReview()).called(1);
    });

    test('리뷰 생성 임계치 충족 시 리뷰 요청 검증', () async {
      when(mockInAppReview.isAvailable()).thenAnswer((_) async => true);
      when(mockInAppReview.requestReview()).thenAnswer((_) async => {});

      // 3회 생성 전까지는 미호출
      await appReviewService.onReviewGenerated();
      await appReviewService.onReviewGenerated();
      verifyNever(mockInAppReview.requestReview());

      // 3회 도달 시 호출 검증
      await appReviewService.onReviewGenerated();
      verify(mockInAppReview.requestReview()).called(1);
    });

    test('강제 리뷰 팝업 호출 검증', () async {
      when(mockInAppReview.isAvailable()).thenAnswer((_) async => true);
      when(mockInAppReview.requestReview()).thenAnswer((_) async => {});

      await appReviewService.forceRequestReview();
      verify(mockInAppReview.requestReview()).called(1);
    });

    test('쿨다운 기간 내에는 임계치를 다시 달성해도 리뷰 팝업을 생략하고 기간 경과 후 재요청한다', () async {
      when(mockInAppReview.isAvailable()).thenAnswer((_) async => true);
      when(mockInAppReview.requestReview()).thenAnswer((_) async => {});

      // 첫 사이클 (3회) -> 요청 발생 + 쿨다운 타임스탬프 저장
      for (int i = 0; i < 3; i++) {
        await appReviewService.onReviewGenerated();
      }
      verify(mockInAppReview.requestReview()).called(1);

      // 쿨다운 내 두 번째 사이클 (3회) -> 생략됨
      for (int i = 0; i < 3; i++) {
        await appReviewService.onReviewGenerated();
      }
      verifyNever(mockInAppReview.requestReview());

      // 15일 전으로 타임스탬프 이동 -> 쿨다운 만료 후 재요청됨
      final prefs = await SharedPreferences.getInstance();
      final expiredMillis = DateTime.now()
          .subtract(const Duration(days: 15))
          .millisecondsSinceEpoch;
      await prefs.setInt('review_last_prompt_timestamp', expiredMillis);

      for (int i = 0; i < 3; i++) {
        await appReviewService.onReviewGenerated();
      }
      verify(mockInAppReview.requestReview()).called(1);
    });

    test('isAvailable()이 false이면 요청하지 않고 쿨다운 타임스탬프도 기록하지 않는다', () async {
      when(mockInAppReview.isAvailable()).thenAnswer((_) async => false);

      for (int i = 0; i < 3; i++) {
        await appReviewService.onReviewGenerated();
      }

      verifyNever(mockInAppReview.requestReview());
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('review_last_prompt_timestamp'), isNull);
    });

    test('requestReview() 예외가 발생해도 호출자에게 전파되지 않는다', () async {
      when(mockInAppReview.isAvailable()).thenAnswer((_) async => true);
      when(mockInAppReview.requestReview()).thenThrow(Exception('store error'));

      await expectLater(appReviewService.forceRequestReview(), completes);
    });

    test('동시에 발생한 이벤트도 직렬화되어 카운트가 유실되지 않고 리뷰 요청이 1회만 실행된다', () async {
      when(mockInAppReview.isAvailable()).thenAnswer((_) async => true);
      when(mockInAppReview.requestReview()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });

      await Future.wait([
        appReviewService.onReviewGenerated(),
        appReviewService.onReviewGenerated(),
        appReviewService.onReviewGenerated(),
      ]);

      verify(mockInAppReview.requestReview()).called(1);
    });

    test('기기 시계가 뒤로 변경되어 미래 타임스탬프가 저장된 경우에도 쿨다운 영구 잠금이 발생하지 않는다', () async {
      when(mockInAppReview.isAvailable()).thenAnswer((_) async => true);
      when(mockInAppReview.requestReview()).thenAnswer((_) async => {});

      final prefs = await SharedPreferences.getInstance();
      final futureMillis = DateTime.now()
          .add(const Duration(days: 30))
          .millisecondsSinceEpoch;
      await prefs.setInt('review_last_prompt_timestamp', futureMillis);

      for (int i = 0; i < 3; i++) {
        await appReviewService.onReviewGenerated();
      }

      verify(mockInAppReview.requestReview()).called(1);
    });
  });
}
