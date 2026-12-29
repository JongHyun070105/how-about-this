import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:review_ai/services/auth_service.dart';
import 'package:review_ai/services/server_time_service.dart';
import 'package:mockito/mockito.dart';
import 'package:review_ai/services/usage_tracking_service.dart';
import 'package:review_ai/services/persistent_storage_service.dart';
import 'package:review_ai/services/remote_config_service.dart';

class MockPersistentStorageService extends PersistentStorageService {
  int getCallCount = 0;
  int setCallCount = 0;
  bool failNextGet = false;
  bool failNextSet = false;
  bool failAllSets = false;
  final Map<String, dynamic> store = {};

  @override
  Future<T?> getValue<T>(
    String fileName,
    String key, {
    bool throwOnError = false,
  }) async {
    getCallCount++;
    if (failNextGet) {
      failNextGet = false;
      throw StateError('Simulated storage read failure');
    }
    return store['$fileName:$key'] as T?;
  }

  @override
  Future<void> setValue<T>(String fileName, String key, T value) async {
    setCallCount++;
    if (failAllSets || failNextSet) {
      failNextSet = false;
      throw StateError('Simulated storage setValue failure');
    }
    store['$fileName:$key'] = value;
  }

  @override
  Future<void> setValues(String fileName, Map<String, dynamic> updates) async {
    setCallCount++;
    if (failAllSets || failNextSet) {
      failNextSet = false;
      throw StateError('Simulated storage setValues failure');
    }
    for (final entry in updates.entries) {
      store['$fileName:${entry.key}'] = entry.value;
    }
  }
}

class MockRemoteConfigService extends Mock implements RemoteConfigService {
  @override
  int get maxDailyAiReviews => 10;

  @override
  int get maxDailyRecommendations => 20;
}

void main() {
  late MockPersistentStorageService mockStorage;
  late MockRemoteConfigService mockConfig;
  late UsageTrackingService trackingService;

  setUp(() {
    mockStorage = MockPersistentStorageService();
    mockConfig = MockRemoteConfigService();
    trackingService = UsageTrackingService(
      mockConfig,
      storageService: mockStorage,
    );
    UsageTrackingService.mockGetCurrentDate = null;
    UsageTrackingService.mockFallbackNow = null;
  });

  tearDown(() {
    UsageTrackingService.mockGetCurrentDate = null;
    UsageTrackingService.mockFallbackNow = null;
  });

  group('UsageTrackingService 캐싱 및 기능 검증', () {
    test('예외 폴백도 KST 날짜를 사용한다', () async {
      final koreaNow = DateTime.now().toUtc().add(const Duration(hours: 9));
      final expectedDate = DateTime.utc(
        koreaNow.year,
        koreaNow.month,
        koreaNow.day,
      ).toIso8601String().substring(0, 10);
      mockStorage.failNextGet = true;

      await trackingService.getReviewCount();

      expect(
        mockStorage.store['usage_data.json:last_reset_date'],
        expectedDate,
      );
    });

    test('최초 사용량 조회 시 디스크 I/O가 발생하고 이후 캐시를 사용한다', () async {
      final today = DateTime.utc(2026, 10, 24);
      UsageTrackingService.mockGetCurrentDate = () async => today;
      final todayStr = today.toIso8601String().substring(0, 10);
      mockStorage.store['usage_data.json:review_count'] = 3;
      mockStorage.store['usage_data.json:total_recommendation_count'] = 5;
      mockStorage.store['usage_data.json:last_reset_date'] = todayStr;

      final reviewCount1 = await trackingService.getReviewCount();
      expect(reviewCount1, 3);
      expect(mockStorage.getCallCount, greaterThan(0));

      final initialGetCalls = mockStorage.getCallCount;

      final reviewCount2 = await trackingService.getReviewCount();
      expect(reviewCount2, 3);
      expect(mockStorage.getCallCount, initialGetCalls); // 추가 getCall 없음
    });

    test('카운트 증가 시 캐시가 즉시 반영되며 추가적인 읽기 I/O는 0회다', () async {
      final today = DateTime.utc(2026, 10, 24);
      UsageTrackingService.mockGetCurrentDate = () async => today;
      final todayStr = today.toIso8601String().substring(0, 10);
      mockStorage.store['usage_data.json:review_count'] = 2;
      mockStorage.store['usage_data.json:total_recommendation_count'] = 1;
      mockStorage.store['usage_data.json:last_reset_date'] = todayStr;

      await trackingService.getReviewCount();
      mockStorage.getCallCount = 0;
      mockStorage.setCallCount = 0;

      final success = await trackingService.incrementReviewCount();
      expect(success, isTrue);
      expect(mockStorage.setCallCount, 1); // 쓰기 1회
      expect(mockStorage.getCallCount, 0); // 읽기 0회 (캐시 이용)

      final count = await trackingService.getReviewCount();
      expect(count, 3);
      expect(mockStorage.getCallCount, 0); // 읽기 여전히 0회
    });

    test('새로운 날짜가 도래하면 일일 카운터가 초기화된다 (가상 시간 주입 검증)', () async {
      final baseTime = DateTime(2026, 7, 10, 12, 0);
      UsageTrackingService.mockGetCurrentDate = () async => baseTime;

      // 1. 기준일에 카운트 저장
      mockStorage.store['usage_data.json:review_count'] = 5;
      mockStorage.store['usage_data.json:total_recommendation_count'] = 8;
      mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-10';
      mockStorage.store['usage_data.json:last_access_timestamp'] =
          baseTime.millisecondsSinceEpoch;

      final count1 = await trackingService.getReviewCount();
      expect(count1, 5);

      // 2. 가상 시간을 하루 뒤로 이동
      mockStorage.setCallCount = 0;
      UsageTrackingService.mockGetCurrentDate = () async =>
          baseTime.add(const Duration(days: 1));

      final count2 = await trackingService.getReviewCount();
      expect(count2, 0); // 날짜 변경에 의해 0으로 리셋됨
      expect(mockStorage.setCallCount, 1); // 4개 키가 단일 일괄 쓰기로 저장됨

      final recCount = await trackingService.getTotalRecommendationCount();
      expect(recCount, 0); // 추천 카운트 역시 0으로 리셋됨
    });

    test('시간 변조(Time Manipulation) 감지 시 경고 로그 동작 검증', () async {
      final baseTime = DateTime(2026, 7, 10, 12, 0);

      // 미래 시간으로 먼저 기록함
      mockStorage.store['usage_data.json:review_count'] = 1;
      mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-10';
      mockStorage.store['usage_data.json:last_access_timestamp'] = baseTime
          .add(const Duration(hours: 5))
          .millisecondsSinceEpoch;

      // 과거 시간으로 조회했을 때 예외 크래시 없이 기존 카운트를 유지한다
      UsageTrackingService.mockGetCurrentDate = () async => baseTime;

      expect(await trackingService.getReviewCount(), equals(1));
    });

    test('일일 사용량 제한에 도달하면 추가 카운트 증가가 차단되고 false를 반환한다', () async {
      final baseTime = DateTime(2026, 7, 10, 12, 0);
      UsageTrackingService.mockGetCurrentDate = () async => baseTime;

      mockStorage.store['usage_data.json:review_count'] = 9;
      mockStorage.store['usage_data.json:total_recommendation_count'] = 19;
      mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-10';

      // 1. 임계치 1회 전 (각각 최대 10회, 20회)
      expect(await trackingService.incrementReviewCount(), isTrue);
      expect(await trackingService.incrementTotalRecommendationCount(), isTrue);

      // 2. 임계치 도달 상태 검증
      expect(await trackingService.hasReachedReviewLimit(), isTrue);
      expect(
        await trackingService.hasReachedTotalRecommendationLimit(),
        isTrue,
      );
      expect(await trackingService.getRemainingReviewCount(), equals(0));
      expect(
        await trackingService.getRemainingRecommendationCount(),
        equals(0),
      );

      // 3. 임계치 도달 후 증가 시도 시 차단 및 false 반환 검증
      expect(await trackingService.incrementReviewCount(), isFalse);
      expect(
        await trackingService.incrementTotalRecommendationCount(),
        isFalse,
      );

      // 카운트가 최종 한계 이상으로 늘어나지 않았는지 확인
      expect(await trackingService.getReviewCount(), equals(10));
      expect(await trackingService.getTotalRecommendationCount(), equals(20));
    });

    test('서버 시간 조회 에러 시 로컬 폴백 시간을 기반으로 초기화 및 카운트가 안전하게 연동된다', () async {
      UsageTrackingService.mockGetCurrentDate = () async {
        throw Exception('Server Connection Timeout');
      };
      UsageTrackingService.mockFallbackNow = () => DateTime(2026, 7, 15, 12, 0);

      // 기존 날짜는 7월 10일
      mockStorage.store['usage_data.json:review_count'] = 3;
      mockStorage.store['usage_data.json:total_recommendation_count'] = 5;
      mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-10';

      // 서버 연결 에러 발생 -> 7월 15일 폴백을 기준으로 리셋이 발생해야 함
      final count = await trackingService.getReviewCount();
      expect(count, 0); // 새 날짜(7월 15일) 기준으로 카운트가 0으로 정상 리셋됨
      expect(
        mockStorage.store['usage_data.json:last_reset_date'],
        equals('2026-07-15'),
      );
      expect(
        mockStorage.store['usage_data.json:last_access_timestamp'],
        isA<int>(),
      );
    });

    test('clearCache()는 세션 날짜 캐시(_lastCheckedDate)도 함께 초기화한다', () async {
      final today = DateTime.utc(2026, 7, 10);
      UsageTrackingService.mockGetCurrentDate = () async => today;
      mockStorage.store['usage_data.json:review_count'] = 2;
      mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-10';

      expect(await trackingService.getReviewCount(), equals(2));

      // 외부에서 저장소 값이 변경된 후 clearCache() 호출 시 재로드 및 재검증되어야 함
      mockStorage.store['usage_data.json:review_count'] = 4;
      mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-09';
      trackingService.clearCache();

      expect(await trackingService.getReviewCount(), equals(0));
      expect(
        mockStorage.store['usage_data.json:last_reset_date'],
        equals('2026-07-10'),
      );
    });

    test('기기 시계를 과거 날짜로 되돌려도 일일 사용량 카운터가 초기화되지 않는다', () async {
      final today = DateTime.utc(2026, 7, 10, 12, 0);
      mockStorage.store['usage_data.json:review_count'] = 10;
      mockStorage.store['usage_data.json:total_recommendation_count'] = 20;
      mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-10';
      mockStorage.store['usage_data.json:last_access_timestamp'] =
          today.millisecondsSinceEpoch;

      // 시계를 하루 과거로 조작한 상황
      UsageTrackingService.mockGetCurrentDate = () async =>
          DateTime.utc(2026, 7, 9, 12, 0);

      expect(await trackingService.getReviewCount(), equals(10));
      expect(await trackingService.getTotalRecommendationCount(), equals(20));
      expect(await trackingService.hasReachedReviewLimit(), isTrue);
      expect(
        await trackingService.hasReachedTotalRecommendationLimit(),
        isTrue,
      );
      expect(
        mockStorage.store['usage_data.json:last_reset_date'],
        equals('2026-07-10'),
      );
    });

    test(
      '서버 시간 조회 실패(폴백 로컬 시계) 시 이미 소진된 일일 쿼터를 초기화하거나 미래 시각을 저장하지 않는다',
      () async {
        final today = DateTime.utc(2026, 7, 10);
        mockStorage.store['usage_data.json:review_count'] = 10;
        mockStorage.store['usage_data.json:total_recommendation_count'] = 20;
        mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-10';
        mockStorage.store['usage_data.json:last_access_timestamp'] =
            today.millisecondsSinceEpoch;

        UsageTrackingService.mockGetCurrentDate = null;
        AuthService.setMockToken(
          accessToken: 'tok',
          expiry: DateTime.now().add(const Duration(hours: 1)),
        );
        ServerTimeService.clearCache();
        // 사용자가 비행기 모드에서 로컬 시계를 다음 날로 변경한 상황 시뮬레이션
        ServerTimeService.setClockForTesting(
          () => DateTime.utc(2026, 7, 11, 12, 0),
        );
        ServerTimeService.setClientForTesting(
          MockClient((_) async => http.Response('offline', 503)),
        );
        addTearDown(() {
          ServerTimeService.clearCache();
          ServerTimeService.setClientForTesting(null);
          ServerTimeService.setClockForTesting(null);
        });

        expect(await trackingService.getReviewCount(), equals(10));
        expect(await trackingService.hasReachedReviewLimit(), isTrue);
        expect(
          mockStorage.store['usage_data.json:last_reset_date'],
          equals('2026-07-10'),
        );
        expect(
          mockStorage.store['usage_data.json:last_access_timestamp'],
          equals(today.millisecondsSinceEpoch),
        );

        // 이후 서버 시간이 복구되어 실제 다음 날을 반환하면 정상 초기화
        ServerTimeService.clearCache();
        ServerTimeService.setClientForTesting(
          MockClient(
            (_) async => http.Response(
              json.encode({
                'serverTime': '2026-07-11T00:00:00.000Z',
                'timestamp': DateTime.utc(2026, 7, 11).millisecondsSinceEpoch,
              }),
              200,
            ),
          ),
        );
        expect(await trackingService.getReviewCount(), equals(0));
      },
    );

    test(
      '디스크 저장 실패 시 increment 캐시가 오염되지 않고 읽기/제한 조회는 폴백 오류로 크래시하지 않는다',
      () async {
        final today = DateTime.utc(2026, 7, 10);
        UsageTrackingService.mockGetCurrentDate = () async => today;
        mockStorage.store['usage_data.json:review_count'] = 0;
        mockStorage.store['usage_data.json:total_recommendation_count'] = 0;
        mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-10';
        mockStorage.store['usage_data.json:last_access_timestamp'] =
            today.millisecondsSinceEpoch;

        // setValue 실패 시 메모리 캐시 카운트가 증가하지 않아야 함
        mockStorage.failNextSet = true;
        await expectLater(
          trackingService.incrementReviewCount(),
          throwsStateError,
        );
        expect(await trackingService.getReviewCount(), equals(0));

        mockStorage.failNextSet = true;
        await expectLater(
          trackingService.incrementTotalRecommendationCount(),
          throwsStateError,
        );
        expect(await trackingService.getTotalRecommendationCount(), equals(0));

        // 서버 시간 조회 + 폴백 setValues가 동시에 실패해도 조회 API가 예외를 던지지 않아야 함
        trackingService.clearCache();
        mockStorage.store['usage_data.json:last_reset_date'] = '2026-07-09';
        UsageTrackingService.mockGetCurrentDate = () async =>
            throw Exception('server down');
        UsageTrackingService.mockFallbackNow = () => DateTime(2026, 7, 10, 12);
        mockStorage.failAllSets = true;

        expect(await trackingService.getReviewCount(), equals(0));
        expect(await trackingService.hasReachedReviewLimit(), isFalse);
      },
    );
  });
}
