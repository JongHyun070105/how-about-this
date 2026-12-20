import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:dio/dio.dart';
import 'package:review_ai/services/kakao_api_service.dart';
import 'package:review_ai/services/auth_service.dart';
import 'package:review_ai/utils/network_utils.dart';
import 'package:review_ai/data/models/location_models.dart';

class MockDio extends Mock implements Dio {
  int getCallCount = 0;
  String? lastPath;
  Map<String, dynamic>? lastQueryParams;
  Options? lastOptions;

  Response? mockResponse;
  Completer<Response>? responseCompleter;
  Object? mockError;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    void Function(int, int)? onReceiveProgress,
  }) async {
    getCallCount++;
    lastPath = path;
    lastQueryParams = queryParameters;
    lastOptions = options;

    if (mockError != null) {
      throw mockError!;
    }

    final pendingResponse = responseCompleter;
    if (pendingResponse != null) {
      final res = await pendingResponse.future;
      return Response<T>(
        data: res.data as T?,
        headers: res.headers,
        requestOptions: res.requestOptions,
        isRedirect: res.isRedirect,
        statusCode: res.statusCode,
        statusMessage: res.statusMessage,
        redirects: res.redirects,
        extra: res.extra,
      );
    }

    final res = mockResponse;
    if (res != null) {
      return Response<T>(
        data: res.data as T?,
        headers: res.headers,
        requestOptions: res.requestOptions,
        isRedirect: res.isRedirect,
        statusCode: res.statusCode,
        statusMessage: res.statusMessage,
        redirects: res.redirects,
        extra: res.extra,
      );
    }

    throw Exception('MockResponse not configured');
  }
}

void main() {
  late MockDio mockDio;
  late KakaoApiService kakaoApiService;

  final testResponseData = {
    'documents': [
      {
        'id': '12345',
        'place_name': '맛있는 짜장면집',
        'distance': '150',
        'road_address_name': '서울 강남구 역삼로 123',
        'address_name': '서울 강남구 역삼동 789',
        'phone': '02-123-4567',
        'category_name': '음식점 > 중식 > 중화요리',
        'x': '127.027610',
        'y': '37.497942',
        'place_url': 'http://place.map.kakao.com/123456',
      },
    ],
    'meta': {'is_end': true, 'pageable_count': 1, 'total_count': 1},
  };

  setUp(() {
    mockDio = MockDio();
    kakaoApiService = KakaoApiService(dio: mockDio);

    // NetworkUtils 인터넷 연결 우회 설정
    NetworkUtils.mockConnectivityResult = true;

    // AuthService JWT 우회 토큰 설정 (만료시간 1시간 뒤)
    AuthService.setMockToken(
      accessToken: 'mock_jwt_access_token',
      expiry: DateTime.now().add(const Duration(hours: 1)),
    );
  });

  group('KakaoApiService 캐싱 및 예외 단위 테스트', () {
    test('최초 맛집 검색 시 네트워크 API(Dio) 호출이 발생하고, 이후 캐시 맵에서 서빙한다', () async {
      mockDio.mockResponse = Response(
        requestOptions: RequestOptions(path: '/api/kakao-local'),
        data: testResponseData,
        statusCode: 200,
      );

      const params = RestaurantSearchParams(
        query: '짜장면',
        latitude: 37.497942,
        longitude: 127.027610,
        radius: 1000,
      );

      // 1. 최초 검색
      final response1 = await kakaoApiService.searchPlaces(params);
      expect(response1.documents.length, 1);
      expect(response1.documents.first.placeName, '맛있는 짜장면집');
      expect(mockDio.getCallCount, 1); // Dio 1회 호출 발생

      final initialGetCalls = mockDio.getCallCount;

      // 2. 2회차 연속 검색 (동일 파라미터)
      final response2 = await kakaoApiService.searchPlaces(params);
      expect(response2.documents.length, 1);
      expect(response2.documents.first.placeName, '맛있는 짜장면집');
      expect(mockDio.getCallCount, initialGetCalls); // 캐시 적용되어 추가 Dio 호출 없음
    });

    test('동일한 검색이 진행 중이면 하나의 네트워크 요청을 공유한다', () async {
      final responseCompleter = Completer<Response>();
      mockDio.responseCompleter = responseCompleter;
      const params = RestaurantSearchParams(
        query: '김치찌개',
        latitude: 37.497942,
        longitude: 127.027610,
      );

      final firstSearch = kakaoApiService.searchPlaces(params);
      final secondSearch = kakaoApiService.searchPlaces(params);
      await Future<void>.delayed(Duration.zero);

      expect(mockDio.getCallCount, 1);
      responseCompleter.complete(
        Response(
          requestOptions: RequestOptions(path: '/api/kakao-local'),
          statusCode: 200,
          data: testResponseData,
        ),
      );

      final results = await Future.wait([firstSearch, secondSearch]);
      expect(results[0].documents.single.id, '12345');
      expect(results[1].documents.single.id, '12345');
      expect(mockDio.getCallCount, 1);
    });

    test('캐시 유효기간(5분)이 지난 뒤 검색하면 캐시를 파기하고 다시 API를 조회한다', () async {
      mockDio.mockResponse = Response(
        requestOptions: RequestOptions(path: '/api/kakao-local'),
        data: testResponseData,
        statusCode: 200,
      );

      const params = RestaurantSearchParams(
        query: '짬뽕',
        latitude: 37.497942,
        longitude: 127.027610,
      );

      // 1. 최초 검색
      await kakaoApiService.searchPlaces(params);
      expect(mockDio.getCallCount, 1);

      // 2. 캐시 강제 만료 처리 (6분 전 시각으로 캐시 타임스탬프 조작)
      final cacheKey = kakaoApiService.searchCache.keys.single;
      expect(kakaoApiService.searchCache.containsKey(cacheKey), isTrue);

      final originalResponse = kakaoApiService.searchCache[cacheKey]!.response;
      kakaoApiService.searchCache[cacheKey] = CachedSearchResult(
        response: originalResponse,
        timestamp: DateTime.now().subtract(const Duration(minutes: 6)),
      );

      // 3. 만료 후 재조회
      await kakaoApiService.searchPlaces(params);
      expect(mockDio.getCallCount, 2); // 캐시 만료로 인해 Dio 추가 1회 호출됨
    });

    test('clearCache()를 실행하면 등록된 캐시 데이터가 완전히 정리되어 다시 API 조회를 일으킨다', () async {
      mockDio.mockResponse = Response(
        requestOptions: RequestOptions(path: '/api/kakao-local'),
        data: testResponseData,
        statusCode: 200,
      );

      const params = RestaurantSearchParams(
        query: '탕수육',
        latitude: 37.497942,
        longitude: 127.027610,
      );

      await kakaoApiService.searchPlaces(params);
      expect(mockDio.getCallCount, 1);

      // 캐시 클리어
      kakaoApiService.clearCache();
      expect(kakaoApiService.searchCache.isEmpty, isTrue);

      // 재조회
      await kakaoApiService.searchPlaces(params);
      expect(mockDio.getCallCount, 2); // 캐시 클리어로 인해 다시 Dio를 호출함
    });

    test('Dio 예외 발생 시 - Connection Timeout에 대해 네트워크 시간 초과 에러를 반환한다', () async {
      mockDio.mockError = DioException(
        requestOptions: RequestOptions(path: '/api/kakao-local'),
        type: DioExceptionType.connectionTimeout,
      );

      const params = RestaurantSearchParams(
        query: '울면',
        latitude: 37.497942,
        longitude: 127.027610,
      );

      expect(
        () => kakaoApiService.searchPlaces(params),
        throwsA(
          isA<KakaoApiException>().having(
            (e) => e.message,
            'message',
            contains('시간이 초과되었습니다'),
          ),
        ),
      );
    });

    test('Dio 예외 발생 시 - 401 응답에 대해 인증 에러를 반환한다', () async {
      mockDio.mockError = DioException(
        requestOptions: RequestOptions(path: '/api/kakao-local'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/api/kakao-local'),
          statusCode: 401,
        ),
      );

      const params = RestaurantSearchParams(
        query: '짜장면',
        latitude: 37.497942,
        longitude: 127.027610,
      );

      expect(
        () => kakaoApiService.searchPlaces(params),
        throwsA(
          isA<KakaoApiException>().having(
            (e) => e.message,
            'message',
            contains('인증이 필요합니다'),
          ),
        ),
      );
    });

    test('searchCache는 50개 항목을 초과하지 않고 가장 오래된 항목을 제거해야 함', () async {
      mockDio.mockResponse = Response(
        requestOptions: RequestOptions(path: '/api/kakao-local'),
        statusCode: 200,
        data: testResponseData,
      );

      for (int i = 0; i < 55; i++) {
        await kakaoApiService.searchPlaces(
          RestaurantSearchParams(
            query: '음식_$i',
            latitude: 37.0 + (i * 0.001),
            longitude: 127.0,
          ),
        );
      }

      expect(kakaoApiService.searchCache.length, lessThanOrEqualTo(50));
      // 가장 처음 들어갔던 0번은 퇴출되어 캐시에 없어야 함
      final cachedQueries = kakaoApiService.searchCache.keys
          .map((key) => (jsonDecode(key) as Map<String, dynamic>)['query'])
          .toSet();
      expect(cachedQueries.contains('음식_0'), isFalse);
    });

    test('페이지나 검색 반경이 다른 요청에는 별도 캐시 항목을 사용한다', () async {
      mockDio.mockResponse = Response(
        requestOptions: RequestOptions(path: '/api/kakao-local'),
        statusCode: 200,
        data: testResponseData,
      );

      const firstPage = RestaurantSearchParams(
        query: '김치찌개',
        latitude: 37.497942,
        longitude: 127.027610,
        radius: 1000,
        page: 1,
      );
      const secondPage = RestaurantSearchParams(
        query: '김치찌개',
        latitude: 37.497942,
        longitude: 127.027610,
        radius: 1000,
        page: 2,
      );
      const widerRadius = RestaurantSearchParams(
        query: '김치찌개',
        latitude: 37.497942,
        longitude: 127.027610,
        radius: 2000,
        page: 1,
      );

      await kakaoApiService.searchPlaces(firstPage);
      await kakaoApiService.searchPlaces(secondPage);
      await kakaoApiService.searchPlaces(widerRadius);

      expect(mockDio.getCallCount, 3);
      expect(kakaoApiService.searchCache, hasLength(3));
    });

    test(
      '비정상 HTTP 상태 코드는 statusCode와 원본 메시지를 유지한 KakaoApiException을 던진다',
      () async {
        mockDio.mockResponse = Response(
          requestOptions: RequestOptions(path: '/api/kakao-local'),
          statusCode: 502,
          data: {'error': 'Bad Gateway'},
        );

        const params = RestaurantSearchParams(
          query: '비빔밥',
          latitude: 37.497942,
          longitude: 127.027610,
        );

        await expectLater(
          () => kakaoApiService.searchPlaces(params),
          throwsA(
            isA<KakaoApiException>()
                .having((e) => e.statusCode, 'statusCode', 502)
                .having((e) => e.message, 'message', 'API 호출 실패: 502'),
          ),
        );
      },
    );

    test('CachedSearchResult는 미래 타임스탬프(시계 역행)를 만료 상태로 판정한다', () {
      final futureEntry = CachedSearchResult(
        response: KakaoSearchResponse.fromJson(testResponseData),
        timestamp: DateTime.now().add(const Duration(minutes: 10)),
      );
      expect(futureEntry.isExpired, isTrue);

      final ownedService = KakaoApiService();
      ownedService.dispose();
    });

    test('JSON 객체가 아닌 응답 데이터는 KakaoApiException을 던진다', () async {
      mockDio.mockResponse = Response(
        requestOptions: RequestOptions(path: '/api/kakao-local'),
        statusCode: 200,
        data: ['unexpected'],
      );

      const params = RestaurantSearchParams(
        query: '초밥',
        latitude: 37.497942,
        longitude: 127.027610,
      );

      await expectLater(
        () => kakaoApiService.searchPlaces(params),
        throwsA(isA<KakaoApiException>()),
      );
    });

    test('KakaoPlace.kakaoMapUrl은 특수문자가 포함된 상호명을 URL 인코딩한다', () {
      const place = KakaoPlace(
        id: '1',
        placeName: '피자&치킨, 강남#1',
        categoryName: '음식점 > 양식',
        categoryGroupCode: 'FD6',
        categoryGroupName: '음식점',
        phone: '',
        addressName: '서울 강남구',
        x: '127.0',
        y: '37.5',
      );
      expect(
        place.kakaoMapUrl,
        'https://map.kakao.com/link/map/${Uri.encodeComponent('피자&치킨, 강남#1')},37.5,127.0',
      );
    });
  });
}
