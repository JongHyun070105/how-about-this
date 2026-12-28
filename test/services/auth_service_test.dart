import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:review_ai/services/auth_service.dart';

// FlutterSecureStorage를 시뮬레이션하기 위한 가짜 인메모리 저장소 클래스
class FakeSecureStorage implements FlutterSecureStorage {
  final Map<String, String> _data = {};

  @override
  Future<String?> read({
    required String key,
    dynamic iOptions,
    dynamic aOptions,
    dynamic lOptions,
    dynamic mOptions,
    dynamic wOptions,
    dynamic webOptions,
  }) async {
    return _data[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    dynamic iOptions,
    dynamic aOptions,
    dynamic lOptions,
    dynamic mOptions,
    dynamic wOptions,
    dynamic webOptions,
  }) async {
    if (value == null) {
      _data.remove(key);
    } else {
      _data[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    dynamic iOptions,
    dynamic aOptions,
    dynamic lOptions,
    dynamic mOptions,
    dynamic wOptions,
    dynamic webOptions,
  }) async {
    _data.remove(key);
  }

  @override
  Future<void> deleteAll({
    dynamic iOptions,
    dynamic aOptions,
    dynamic lOptions,
    dynamic mOptions,
    dynamic wOptions,
    dynamic webOptions,
  }) async {
    _data.clear();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeSecureStorage fakeStorage;

  setUp(() {
    fakeStorage = FakeSecureStorage();
    AuthService.mockStorage = fakeStorage;
    AuthService.mockAppVersion = '1.2.3';
    AuthService.mockDeviceInfo = 'Test-Android-Device';
    AuthService.mockAppCheckTokenProvider = () async => 'app-check-token';
    AuthService.setMockToken(
      accessToken: null,
      refreshToken: null,
      expiry: null,
    );
  });

  tearDown(() {
    AuthService.mockStorage = null;
    AuthService.mockClient = null;
    AuthService.mockAppVersion = null;
    AuthService.mockDeviceInfo = null;
    AuthService.mockAppCheckTokenProvider = null;
    AuthService.setMockToken(
      accessToken: null,
      refreshToken: null,
      expiry: null,
    );
  });

  group('AuthService - 초기화 및 로컬 캐시 조회 테스트', () {
    test('initialize() 실행 시 secure storage의 기존 토큰 정보들을 캐시에 적재해야 함', () async {
      await fakeStorage.write(key: 'access_token', value: 'old_access');
      await fakeStorage.write(key: 'refresh_token', value: 'old_refresh');
      final expiryTime = DateTime.now().add(const Duration(hours: 1));
      await fakeStorage.write(
        key: 'token_expiry',
        value: expiryTime.toIso8601String(),
      );
      await fakeStorage.write(key: 'device_id', value: 'my_unique_device_id');

      await AuthService.initialize();

      // 캐시 유효 상태이므로 HTTP 요청 없이 캐시 반환 확인
      final token = await AuthService.getValidAccessToken();
      expect(token, equals('old_access'));
    });

    test('캐시가 유효하고 만료시간이 1분 이상 넉넉한 경우 캐시된 토큰을 즉시 반환해야 함', () async {
      final expiryTime = DateTime.now().add(const Duration(minutes: 5));
      AuthService.setMockToken(
        accessToken: 'cached_token_abc',
        refreshToken: 'refresh_token_abc',
        expiry: expiryTime,
      );

      final token = await AuthService.getValidAccessToken();
      expect(token, equals('cached_token_abc'));
    });
  });

  group('AuthService - 토큰 신규 요청 및 갱신 API 테스트', () {
    test(
      '캐시가 만료되었으나 리프레시 토큰이 있는 경우, /api/auth/refresh 를 호출해 토큰을 갱신해야 함',
      () async {
        final expiredTime = DateTime.now().subtract(const Duration(minutes: 1));
        AuthService.setMockToken(
          accessToken: 'expired_access',
          refreshToken: 'valid_refresh_token',
          expiry: expiredTime,
        );

        bool refreshCalled = false;
        AuthService.mockClient = MockClient((request) async {
          if (request.url.path == '/api/auth/refresh') {
            refreshCalled = true;
            expect(request.method, equals('POST'));
            expect(
              request.headers['x-firebase-appcheck'],
              equals('app-check-token'),
            );
            final Map<String, dynamic> body = jsonDecode(request.body);
            expect(body['refreshToken'], equals('valid_refresh_token'));

            return http.Response(
              jsonEncode({
                'accessToken': 'newly_refreshed_access_token',
                'expiresIn': 3600,
              }),
              200,
            );
          }
          return http.Response('Not Found', 404);
        });

        final token = await AuthService.getValidAccessToken();
        expect(token, equals('newly_refreshed_access_token'));
        expect(refreshCalled, isTrue);

        // 토큰 갱신 시 secure storage에 정상 쓰기 완료 확인
        expect(
          await fakeStorage.read(key: 'access_token'),
          equals('newly_refreshed_access_token'),
        );
      },
    );

    test(
      '리프레시 토큰이 없거나 만료된 상태에서 /api/auth/token 호출로 완전히 새로운 토큰셋을 받아와야 함',
      () async {
        bool tokenApiCalled = false;
        AuthService.mockClient = MockClient((request) async {
          if (request.url.path == '/api/auth/token') {
            tokenApiCalled = true;
            expect(request.method, equals('POST'));
            expect(
              request.headers['x-firebase-appcheck'],
              equals('app-check-token'),
            );
            final Map<String, dynamic> body = jsonDecode(request.body);
            expect(body['deviceId'], isNotNull);
            expect(body['appVersion'], equals('1.2.3'));
            expect(body['deviceInfo'], equals('Test-Android-Device'));

            return http.Response(
              jsonEncode({
                'accessToken': 'fresh_new_access_token',
                'refreshToken': 'fresh_new_refresh_token',
                'expiresIn': 7200,
              }),
              200,
            );
          }
          return http.Response('Not Found', 404);
        });

        final token = await AuthService.getValidAccessToken();
        expect(token, equals('fresh_new_access_token'));
        expect(tokenApiCalled, isTrue);

        expect(
          await fakeStorage.read(key: 'access_token'),
          equals('fresh_new_access_token'),
        );
        expect(
          await fakeStorage.read(key: 'refresh_token'),
          equals('fresh_new_refresh_token'),
        );
        expect(await fakeStorage.read(key: 'token_expiry'), isNotNull);
      },
    );

    test('App Check 토큰을 얻지 못하면 증명 헤더 없이 호환 요청을 보낸다', () async {
      AuthService.mockAppCheckTokenProvider = () async => null;
      AuthService.mockClient = MockClient((request) async {
        expect(request.url.path, '/api/auth/token');
        expect(request.headers['x-firebase-appcheck'], isNull);
        return http.Response(
          jsonEncode({
            'accessToken': 'monitor_mode_access_token',
            'refreshToken': 'monitor_mode_refresh_token',
            'expiresIn': 3600,
          }),
          200,
        );
      });

      expect(
        await AuthService.getValidAccessToken(),
        'monitor_mode_access_token',
      );
    });
  });

  group('AuthService - 네트워크 에러 및 API 실패 대응 테스트', () {
    test('API 서버 응답이 400 이상인 경우 AuthException을 던져야 함', () async {
      AuthService.mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'message': 'Invalid credentials'}),
          400,
        );
      });

      expect(
        () => AuthService.getValidAccessToken(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('연결할 수 없습니다'),
          ),
        ),
      );
    });

    test(
      'API 서버 응답의 JSON 포맷이 잘못되었거나 필수 필드가 누락된 경우 AuthException을 던져야 함',
      () async {
        AuthService.mockClient = MockClient((request) async {
          return http.Response(
            jsonEncode({'wrong_key': 'no_token'}),
            200, // Status 200 이지만 필수 필드 누락
          );
        });

        expect(
          () => AuthService.getValidAccessToken(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.message,
              'message',
              contains('필수 필드가 누락'),
            ),
          ),
        );
      },
    );

    test('네트워크 타임아웃 발생 시 AuthException을 던져야 함', () async {
      AuthService.mockClient = MockClient((request) async {
        throw http.ClientException('Timeout');
      });

      await expectLater(
        () => AuthService.getValidAccessToken(),
        throwsA(isA<AuthException>()),
      );
    });

    test(
      '동시에 여러 getValidAccessToken() 호출 시 단 한 번만 네트워크 요청을 수행해야 함 (Single In-Flight)',
      () async {
        int requestCount = 0;
        final completer = Completer<http.Response>();
        AuthService.mockClient = MockClient((request) {
          requestCount++;
          return completer.future;
        });

        final futures = [
          AuthService.getValidAccessToken(),
          AuthService.getValidAccessToken(),
          AuthService.getValidAccessToken(),
        ];
        await Future<void>.delayed(Duration.zero);
        expect(requestCount, equals(1));

        completer.complete(
          http.Response(
            jsonEncode({
              'accessToken': 'concurrent_token',
              'refreshToken': 'concurrent_refresh',
              'expiresIn': 3600,
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );

        final results = await Future.wait(futures);

        expect(requestCount, equals(1));
        expect(results[0], equals('concurrent_token'));
        expect(results[1], equals('concurrent_token'));
        expect(results[2], equals('concurrent_token'));
      },
    );

    test('리프레시 실패 후 새 토큰 발급 폴백 중에도 동시 요청은 단일 토큰 발급을 공유해야 함', () async {
      AuthService.setMockToken(
        accessToken: 'expired_access',
        refreshToken: 'invalid_refresh',
        expiry: DateTime.now().subtract(const Duration(minutes: 5)),
      );

      int refreshCalls = 0;
      int tokenCalls = 0;
      final tokenStarted = Completer<void>();
      final tokenCompleter = Completer<http.Response>();
      AuthService.mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/api/auth/refresh')) {
          refreshCalls++;
          return http.Response('{"error":"invalid refresh"}', 401);
        }
        if (request.url.path.endsWith('/api/auth/token')) {
          tokenCalls++;
          if (!tokenStarted.isCompleted) tokenStarted.complete();
          return tokenCompleter.future;
        }
        return http.Response('Not Found', 404);
      });

      final first = AuthService.getValidAccessToken();
      await tokenStarted.future;
      final second = AuthService.getValidAccessToken();

      tokenCompleter.complete(
        http.Response(
          jsonEncode({
            'accessToken': 'reissued_token',
            'refreshToken': 'reissued_refresh',
            'expiresIn': 3600,
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );

      final results = await Future.wait([first, second]);
      expect(refreshCalls, equals(1));
      expect(tokenCalls, equals(1));
      expect(results, equals(['reissued_token', 'reissued_token']));
    });
  });

  group('AuthService - 로그아웃 테스트', () {
    test(
      'logout() 호출 시 secure storage 및 메모리 내 모든 토큰 데이터가 말끔히 소거되어야 함',
      () async {
        await fakeStorage.write(key: 'access_token', value: 'my_access');
        await fakeStorage.write(key: 'refresh_token', value: 'my_refresh');
        await fakeStorage.write(
          key: 'token_expiry',
          value: DateTime.now().toIso8601String(),
        );
        await fakeStorage.write(key: 'device_id', value: 'preserved_device_id');

        // 임의 캐싱 세팅
        AuthService.setMockToken(
          accessToken: 'my_access',
          refreshToken: 'my_refresh',
          expiry: DateTime.now().add(const Duration(hours: 1)),
        );

        await AuthService.logout();

        expect(await fakeStorage.read(key: 'access_token'), isNull);
        expect(await fakeStorage.read(key: 'refresh_token'), isNull);
        expect(await fakeStorage.read(key: 'token_expiry'), isNull);

        // deviceId는 logout() 이후에도 삭제되지 않고 그대로 유지되어야 함
        expect(
          await fakeStorage.read(key: 'device_id'),
          equals('preserved_device_id'),
        );
      },
    );

    test('진행 중인 토큰 발급 도중 logout()이 호출되면 만료된 응답이 스토리지에 저장되지 않는다', () async {
      final tokenCompleter = Completer<http.Response>();
      AuthService.mockClient = MockClient((request) => tokenCompleter.future);

      final pending = AuthService.getValidAccessToken();
      await Future<void>.delayed(Duration.zero);

      await AuthService.logout();

      tokenCompleter.complete(
        http.Response(
          jsonEncode({
            'accessToken': 'stale_access',
            'refreshToken': 'stale_refresh',
            'expiresIn': 3600,
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await pending;

      expect(await fakeStorage.read(key: 'access_token'), isNull);
      expect(await fakeStorage.read(key: 'refresh_token'), isNull);
    });

    test('invalidateAccessToken()은 일치하는 액세스 토큰만 제거하고 리프레시 토큰은 유지한다', () async {
      await fakeStorage.write(key: 'access_token', value: 'old_access');
      await fakeStorage.write(key: 'refresh_token', value: 'valid_refresh');
      AuthService.setMockToken(
        accessToken: 'old_access',
        refreshToken: 'valid_refresh',
        expiry: DateTime.now().add(const Duration(hours: 1)),
      );

      // 일치하지 않는 토큰 전달 시 기존 캐시를 유지
      await AuthService.invalidateAccessToken(failedToken: 'different_token');
      expect(await AuthService.getValidAccessToken(), equals('old_access'));

      // 일치하는 토큰 전달 시 액세스 토큰만 삭제 후 리프레시로 재발급
      await AuthService.invalidateAccessToken(failedToken: 'old_access');
      expect(await fakeStorage.read(key: 'access_token'), isNull);
      expect(
        await fakeStorage.read(key: 'refresh_token'),
        equals('valid_refresh'),
      );

      AuthService.mockClient = MockClient((request) async {
        expect(request.url.path, endsWith('/api/auth/refresh'));
        return http.Response(
          jsonEncode({'accessToken': 'refreshed_after_401', 'expiresIn': 3600}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      expect(
        await AuthService.getValidAccessToken(),
        equals('refreshed_after_401'),
      );
    });

    test('이미 무효화된 failedToken의 중복 401 무효화는 진행 중인 리프레시 캐싱을 방해하지 않는다', () async {
      AuthService.setMockToken(
        accessToken: 'stale_token',
        refreshToken: 'valid_refresh',
        expiry: DateTime.now().add(const Duration(hours: 1)),
      );

      final refreshCompleter = Completer<http.Response>();
      int refreshCalls = 0;
      AuthService.mockClient = MockClient((request) {
        refreshCalls++;
        return refreshCompleter.future;
      });

      // 첫 번째 401 무효화 후 리프레시 시작
      await AuthService.invalidateAccessToken(failedToken: 'stale_token');
      final refreshFuture = AuthService.getValidAccessToken();
      await Future<void>.delayed(Duration.zero);

      // 리프레시 진행 중 동일 failedToken에 대한 두 번째 401 무효화 도착 (멱등 무시)
      await AuthService.invalidateAccessToken(failedToken: 'stale_token');

      refreshCompleter.complete(
        http.Response(
          jsonEncode({'accessToken': 'fresh_after_dup_401', 'expiresIn': 3600}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );

      expect(await refreshFuture, equals('fresh_after_dup_401'));
      // 새 토큰이 정상 캐싱되어 재호출 시 네트워크 리프레시가 추가 발생하지 않아야 함
      expect(
        await AuthService.getValidAccessToken(),
        equals('fresh_after_dup_401'),
      );
      expect(refreshCalls, equals(1));
    });

    test(
      '리프레시 503/429 일시 오류 시 리프레시 토큰을 보존하고 /api/auth/token으로 폴백하지 않는다',
      () async {
        await fakeStorage.write(key: 'refresh_token', value: 'keep_me_refresh');
        AuthService.setMockToken(
          accessToken: 'expired',
          refreshToken: 'keep_me_refresh',
          expiry: DateTime.now().subtract(const Duration(minutes: 5)),
        );

        var tokenCalls = 0;
        AuthService.mockClient = MockClient((request) async {
          if (request.url.path.endsWith('/api/auth/refresh')) {
            return http.Response('Service Unavailable', 503);
          }
          tokenCalls++;
          return http.Response('Unexpected', 500);
        });

        await expectLater(
          AuthService.getValidAccessToken(),
          throwsA(isA<AuthException>()),
        );
        expect(tokenCalls, 0);
        expect(
          await fakeStorage.read(key: 'refresh_token'),
          equals('keep_me_refresh'),
        );
      },
    );

    test(
      '리프레시 TimeoutException 시 2차 /api/auth/token 요청 없이 즉시 AuthException을 던진다',
      () async {
        AuthService.setMockToken(
          accessToken: 'expired',
          refreshToken: 'valid_refresh',
          expiry: DateTime.now().subtract(const Duration(minutes: 5)),
        );

        var tokenCalls = 0;
        AuthService.mockClient = MockClient((request) async {
          if (request.url.path.endsWith('/api/auth/refresh')) {
            throw TimeoutException('refresh timed out');
          }
          tokenCalls++;
          return http.Response('Unexpected', 500);
        });

        await expectLater(
          AuthService.getValidAccessToken(),
          throwsA(isA<AuthException>()),
        );
        expect(tokenCalls, 0);
      },
    );

    test('이전 세션의 리프레시 401 실패가 로그아웃 후 새 세션 토큰을 지우지 않는다', () async {
      AuthService.setMockToken(
        accessToken: 'old_expired',
        refreshToken: 'old_refresh',
        expiry: DateTime.now().subtract(const Duration(minutes: 5)),
      );

      final staleRefreshCompleter = Completer<http.Response>();
      AuthService.mockClient = MockClient((request) {
        if (request.url.path.endsWith('/api/auth/refresh')) {
          return staleRefreshCompleter.future;
        }
        return Future.value(
          http.Response(
            jsonEncode({
              'accessToken': 'new_session_access',
              'refreshToken': 'new_session_refresh',
              'expiresIn': 3600,
            }),
            200,
          ),
        );
      });

      final staleFuture = AuthService.getValidAccessToken();
      await Future<void>.delayed(Duration.zero);

      // 이전 리프레시 대기 중 로그아웃 후 새 세션 로그인 완료
      await AuthService.logout();
      final freshToken = await AuthService.getValidAccessToken();
      expect(freshToken, equals('new_session_access'));

      // 뒤늦게 이전 세션 리프레시가 401로 실패해도 새 세션 토큰을 지우면 안 됨
      staleRefreshCompleter.complete(http.Response('Unauthorized', 401));
      await expectLater(staleFuture, throwsA(isA<AuthException>()));

      expect(
        await fakeStorage.read(key: 'access_token'),
        equals('new_session_access'),
      );
      expect(
        await fakeStorage.read(key: 'refresh_token'),
        equals('new_session_refresh'),
      );
      expect(
        await AuthService.getValidAccessToken(),
        equals('new_session_access'),
      );
    });

    test(
      '진행 중인 리프레시 도중 invalidateAccessToken() 호출 시 다음 요청은 새 세대로 발급·캐싱한다',
      () async {
        // 만료 임박 상태(1분 버퍼 내)에서 기존 토큰이 메모리에 남아 있는 상황
        AuthService.setMockToken(
          accessToken: 'expiring_access',
          refreshToken: 'valid_refresh',
          expiry: DateTime.now().add(const Duration(seconds: 30)),
        );

        final firstRefreshCompleter = Completer<http.Response>();
        var refreshCalls = 0;
        AuthService.mockClient = MockClient((request) async {
          if (request.url.path.endsWith('/api/auth/refresh')) {
            refreshCalls++;
            if (refreshCalls == 1) {
              return firstRefreshCompleter.future;
            }
            return http.Response(
              jsonEncode({
                'accessToken': 'fresh_gen2_token',
                'expiresIn': 3600,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        // 1. 요청 B가 만료 임박으로 리프레시 시작 (generation = G)
        final staleRefresh = AuthService.getValidAccessToken();
        await Future<void>.delayed(Duration.zero);
        expect(refreshCalls, 1);

        // 2. 요청 A가 401로 expiring_access 무효화 후 즉시 재발급 시도 (generation = G + 1)
        await AuthService.invalidateAccessToken(failedToken: 'expiring_access');
        final retryToken = await AuthService.getValidAccessToken();
        expect(retryToken, equals('fresh_gen2_token'));
        expect(refreshCalls, 2);

        // 3. 새 토큰이 정상 캐싱되어 추가 네트워크 호출 없이 재사용되어야 함
        expect(
          await AuthService.getValidAccessToken(),
          equals('fresh_gen2_token'),
        );
        expect(refreshCalls, 2);

        // 4. 지연된 이전 세대 리프레시가 뒤늦게 완료되어도 새 캐시를 덮어쓰지 않아야 함
        firstRefreshCompleter.complete(
          http.Response(
            jsonEncode({'accessToken': 'stale_gen1_token', 'expiresIn': 3600}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        await staleRefresh;
        expect(
          await AuthService.getValidAccessToken(),
          equals('fresh_gen2_token'),
        );
      },
    );

    test(
      'SocketException/TimeoutException 시 isNetworkError가 true인 AuthException을 던진다',
      () async {
        AuthService.mockClient = MockClient((_) async {
          throw const SocketException('No internet');
        });
        await expectLater(
          AuthService.getValidAccessToken(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.isNetworkError,
              'isNetworkError',
              isTrue,
            ),
          ),
        );

        AuthService.setMockToken(
          accessToken: 'expired',
          refreshToken: 'valid_refresh',
          expiry: DateTime.now().subtract(const Duration(minutes: 5)),
        );
        AuthService.mockClient = MockClient((_) async {
          throw const SocketException('No internet');
        });
        await expectLater(
          AuthService.getValidAccessToken(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.isNetworkError,
              'isNetworkError',
              isTrue,
            ),
          ),
        );
      },
    );
  });
}
