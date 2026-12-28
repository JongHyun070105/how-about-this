import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:review_ai/core/utils/logger_service.dart';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';

import 'package:review_ai/config/api_config.dart';
import 'package:review_ai/services/app_attestation_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

void _debugLog(String message) {
  if (kDebugMode) {
    LoggerService.d(message);
  }
}

/// JWT 기반 동적 토큰 인증 서비스
class AuthService {
  @visibleForTesting
  static http.Client? mockClient;

  @visibleForTesting
  static FlutterSecureStorage? mockStorage;

  @visibleForTesting
  static String? mockAppVersion;

  @visibleForTesting
  static String? mockDeviceInfo;

  @visibleForTesting
  static Future<String?> Function()? mockAppCheckTokenProvider;

  static final http.Client _defaultClient = http.Client();

  static http.Client get _client => mockClient ?? _defaultClient;
  static FlutterSecureStorage get _secureStorage => mockStorage ?? _storage;

  static const String _tokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _tokenExpiryKey = 'token_expiry';
  static const String _deviceIdKey = 'device_id';

  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  static String? _cachedAccessToken;
  static String? _cachedRefreshToken;
  static DateTime? _tokenExpiry;
  static String? _deviceId;
  static String? _cachedAppVersion;
  static String? _cachedDeviceInfo;
  static Future<String>? _inFlightTokenRequest;
  static Future<void>? _initFuture;
  static Future<void>? _storageQueue;
  static int _authGeneration = 0;

  static Future<T> _runStorageSerialized<T>(Future<T> Function() action) {
    final previous = _storageQueue;
    final future = previous == null ? action() : previous.then((_) => action());
    final tail = future.then<void>((_) {}, onError: (_) {});
    _storageQueue = tail;
    tail.whenComplete(() {
      if (identical(_storageQueue, tail)) {
        _storageQueue = null;
      }
    });
    return future;
  }

  static bool get _hasValidCachedToken =>
      _cachedAccessToken != null &&
      _tokenExpiry != null &&
      DateTime.now().isBefore(
        _tokenExpiry!.subtract(const Duration(minutes: 1)),
      );

  /// 유효한 액세스 토큰을 반환 (자동 갱신 포함, 동시 요청 중복 방지)
  static Future<String> getValidAccessToken() {
    if (_initFuture == null && _hasValidCachedToken) {
      _debugLog('Using cached access token');
      return Future.value(_cachedAccessToken!);
    }

    if (_inFlightTokenRequest != null) {
      _debugLog('Awaiting existing in-flight token request');
      return _inFlightTokenRequest!;
    }

    final request = _resolveValidAccessToken();
    _inFlightTokenRequest = request;
    return request.whenComplete(() {
      if (identical(_inFlightTokenRequest, request)) {
        _inFlightTokenRequest = null;
      }
    });
  }

  static Future<String> _resolveValidAccessToken() async {
    final pendingInit = _initFuture;
    if (pendingInit != null) {
      await pendingInit;
    }

    if (_hasValidCachedToken) {
      _debugLog('Using cached access token');
      return _cachedAccessToken!;
    }

    return _fetchOrRefreshToken(_authGeneration);
  }

  static Future<String> _fetchOrRefreshToken(int generation) async {
    try {
      // 리프레시 토큰으로 새 액세스 토큰 발급 시도
      if (_cachedRefreshToken != null) {
        try {
          final newToken = await _refreshAccessToken(
            _cachedRefreshToken!,
            generation,
          );
          if (newToken != null) {
            _debugLog('Access token refreshed successfully');
            return newToken;
          }
        } on AuthException {
          rethrow;
        } on TimeoutException {
          _debugLog('Token refresh timeout');
          throw AuthException('서버 응답이 지연되고 있습니다.', isNetworkError: true);
        } on SocketException {
          _debugLog('Token refresh network error');
          throw AuthException('네트워크 연결을 확인해주세요.', isNetworkError: true);
        } catch (e, stack) {
          LoggerService.e('Token refresh unexpected error', e, stack);
        }
      }

      if (generation != _authGeneration) {
        throw AuthException('인증 세션이 초기화되었습니다.');
      }

      // 새 토큰 발급
      _debugLog('Requesting new access token');
      return await _requestNewToken(generation);
    } on AuthException {
      rethrow;
    } catch (e, stack) {
      LoggerService.e('AuthService getValidAccessToken error', e, stack);
      throw AuthException('인증 토큰을 가져올 수 없습니다.');
    }
  }

  /// 새 액세스 토큰 요청
  static Future<String> _requestNewToken(int generation) async {
    try {
      final deviceId = await _getOrCreateDeviceId();
      final appVersion = await _getAppVersion();
      final deviceInfo = await _getDeviceInfo();

      const requestUrl = '${ApiConfig.proxyUrl}/api/auth/token';
      _debugLog('Requesting token from: $requestUrl');
      final appCheckHeaders = await _getAppCheckHeaders();

      final response = await _client
          .post(
            Uri.parse(requestUrl),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': 'ReviewAI-Flutter/$appVersion',
              ...appCheckHeaders,
            },
            body: jsonEncode({
              'deviceId': deviceId,
              'appVersion': appVersion,
              'deviceInfo': deviceInfo,
            }),
          )
          .timeout(const Duration(seconds: 10));

      _debugLog('Token response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['accessToken'] == null ||
            data['refreshToken'] == null ||
            data['expiresIn'] == null) {
          throw AuthException('토큰 응답에 필수 필드가 누락되었습니다.');
        }
        final accessToken = data['accessToken'] as String;
        final refreshToken = data['refreshToken'] as String;
        final expiresIn = data['expiresIn'] as int;

        await _cacheTokens(accessToken, refreshToken, expiresIn, generation);

        return accessToken;
      } else {
        try {
          final errorData = jsonDecode(utf8.decode(response.bodyBytes));
          final message = errorData is Map ? errorData['message'] : errorData;
          _debugLog(
            'Token request failed: $message (Status: ${response.statusCode})',
          );
        } on FormatException {
          _debugLog(
            'Token request failed with status ${response.statusCode} (Invalid JSON)',
          );
        } catch (e, stack) {
          LoggerService.e('Error decoding token error response', e, stack);
        }
        throw AuthException('인증 서버에 연결할 수 없습니다. 잠시 후 다시 시도해주세요.');
      }
    } on TimeoutException {
      throw AuthException('서버 응답이 지연되고 있습니다.', isNetworkError: true);
    } on SocketException {
      throw AuthException('네트워크 연결을 확인해주세요.', isNetworkError: true);
    } on AuthException {
      rethrow;
    } catch (e, stack) {
      LoggerService.e(
        'AuthService _requestNewToken unexpected error',
        e,
        stack,
      );
      throw AuthException('알 수 없는 인증 오류가 발생했습니다.');
    }
  }

  /// 리프레시 토큰으로 액세스 토큰 갱신
  static Future<String?> _refreshAccessToken(
    String refreshToken,
    int generation,
  ) async {
    final appCheckHeaders = await _getAppCheckHeaders();
    final response = await _client
        .post(
          Uri.parse('${ApiConfig.proxyUrl}/api/auth/refresh'),
          headers: {'Content-Type': 'application/json', ...appCheckHeaders},
          body: jsonEncode({'refreshToken': refreshToken}),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data['accessToken'] == null || data['expiresIn'] == null) {
        throw AuthException('토큰 갱신 응답에 필수 필드가 누락되었습니다.');
      }
      final accessToken = data['accessToken'] as String;
      final expiresIn = data['expiresIn'] as int;

      // 새 액세스 토큰만 캐싱 (리프레시 토큰은 그대로 유지)
      await _cacheAccessToken(accessToken, expiresIn, generation);

      return accessToken;
    } else if (response.statusCode == 400 ||
        response.statusCode == 401 ||
        response.statusCode == 403) {
      // 리프레시 토큰이 거부된 경우에만 현재 세션 토큰을 정리하고 재발급으로 전환
      await _clearTokens(
        clearInFlightRequest: false,
        bumpGeneration: false,
        expectedGeneration: generation,
      );
      return null;
    } else {
      // 429 / 5xx 일시 오류는 유효한 리프레시 토큰을 삭제하지 않고 상위로 전파
      _debugLog('Token refresh transient failure: ${response.statusCode}');
      throw AuthException('인증 서버에 연결할 수 없습니다. 잠시 후 다시 시도해주세요.');
    }
  }

  static Future<Map<String, String>> _getAppCheckHeaders() async {
    final provider =
        mockAppCheckTokenProvider ?? AppAttestationService.getToken;
    final token = await provider();
    if (token == null || token.isEmpty) return const {};
    return {'X-Firebase-AppCheck': token};
  }

  /// 토큰 캐싱 (Secure Storage 사용)
  static Future<void> _cacheTokens(
    String accessToken,
    String refreshToken,
    int expiresIn,
    int generation,
  ) {
    final expiry = DateTime.now().add(Duration(seconds: expiresIn));
    return _runStorageSerialized(() async {
      if (generation != _authGeneration) return;
      await Future.wait([
        _secureStorage.write(key: _tokenKey, value: accessToken),
        _secureStorage.write(key: _refreshTokenKey, value: refreshToken),
        _secureStorage.write(
          key: _tokenExpiryKey,
          value: expiry.toIso8601String(),
        ),
      ]);

      if (generation != _authGeneration) return;
      _cachedAccessToken = accessToken;
      _cachedRefreshToken = refreshToken;
      _tokenExpiry = expiry;
    });
  }

  /// 액세스 토큰만 캐싱
  static Future<void> _cacheAccessToken(
    String accessToken,
    int expiresIn,
    int generation,
  ) {
    final expiry = DateTime.now().add(Duration(seconds: expiresIn));
    return _runStorageSerialized(() async {
      if (generation != _authGeneration) return;
      await Future.wait([
        _secureStorage.write(key: _tokenKey, value: accessToken),
        _secureStorage.write(
          key: _tokenExpiryKey,
          value: expiry.toIso8601String(),
        ),
      ]);

      if (generation != _authGeneration) return;
      _cachedAccessToken = accessToken;
      _tokenExpiry = expiry;
    });
  }

  /// 401 응답 등으로 거부된 액세스 토큰만 무효화 (리프레시 토큰은 보존하여 재발급 허용)
  static Future<void> invalidateAccessToken({String? failedToken}) async {
    if (failedToken != null && _cachedAccessToken != failedToken) {
      return;
    }
    _authGeneration++;
    _cachedAccessToken = null;
    _tokenExpiry = null;
    _inFlightTokenRequest = null;
    await _runStorageSerialized(() async {
      try {
        await Future.wait([
          _secureStorage.delete(key: _tokenKey),
          _secureStorage.delete(key: _tokenExpiryKey),
        ]);
      } catch (e, stack) {
        LoggerService.e('Failed to clear invalidated access token', e, stack);
      }
    });
  }

  /// 토큰 캐시 클리어 (deviceId는 보존)
  static Future<void> _clearTokens({
    bool clearInFlightRequest = true,
    bool bumpGeneration = true,
    int? expectedGeneration,
  }) async {
    if (expectedGeneration != null && expectedGeneration != _authGeneration) {
      return;
    }
    if (bumpGeneration) {
      _authGeneration++;
    }
    _cachedAccessToken = null;
    _cachedRefreshToken = null;
    _tokenExpiry = null;
    if (clearInFlightRequest) {
      _inFlightTokenRequest = null;
    }

    await _runStorageSerialized(() async {
      if (expectedGeneration != null && expectedGeneration != _authGeneration) {
        return;
      }
      await Future.wait([
        _secureStorage.delete(key: _tokenKey),
        _secureStorage.delete(key: _refreshTokenKey),
        _secureStorage.delete(key: _tokenExpiryKey),
      ]);
    });
  }

  /// 디바이스 ID 가져오기 또는 생성
  static Future<String> _getOrCreateDeviceId() async {
    if (_deviceId != null) return _deviceId!;

    _deviceId = await _secureStorage.read(key: _deviceIdKey);

    if (_deviceId == null) {
      _deviceId = const Uuid().v4();
      await _secureStorage.write(key: _deviceIdKey, value: _deviceId!);
      _debugLog('New device ID generated and stored securely');
    }

    return _deviceId!;
  }

  /// 앱 버전 가져오기 (캐싱 적용)
  static Future<String> _getAppVersion() async {
    if (mockAppVersion != null) return mockAppVersion!;
    if (_cachedAppVersion != null) return _cachedAppVersion!;
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      _cachedAppVersion = packageInfo.version;
      return _cachedAppVersion!;
    } catch (e, stack) {
      LoggerService.e('Failed to get app version', e, stack);
      return '1.0.0';
    }
  }

  /// 디바이스 정보 가져오기 (캐싱 적용)
  static Future<String> _getDeviceInfo() async {
    if (mockDeviceInfo != null) return mockDeviceInfo!;
    if (_cachedDeviceInfo != null) return _cachedDeviceInfo!;
    try {
      final deviceInfo = DeviceInfoPlugin();

      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        _cachedDeviceInfo =
            'Android-${androidInfo.version.release}-${androidInfo.model}';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        _cachedDeviceInfo = 'iOS-${iosInfo.systemVersion}-${iosInfo.model}';
      } else {
        _cachedDeviceInfo = 'Unknown-Platform';
      }

      return _cachedDeviceInfo!;
    } catch (e, stack) {
      LoggerService.e('Failed to get device info', e, stack);
      return 'Unknown-Device';
    }
  }

  /// 앱 시작시 캐시된 토큰 로드
  static Future<void> initialize() {
    final existing = _initFuture;
    if (existing != null) return existing;

    final generation = _authGeneration;
    final future = () async {
      try {
        final results = await Future.wait([
          _secureStorage.read(key: _tokenKey),
          _secureStorage.read(key: _refreshTokenKey),
          _secureStorage.read(key: _tokenExpiryKey),
          _secureStorage.read(key: _deviceIdKey),
        ]);

        if (generation != _authGeneration) return;
        _cachedAccessToken ??= results[0];
        _cachedRefreshToken ??= results[1];

        final expiryString = results[2];
        if (_tokenExpiry == null && expiryString != null) {
          _tokenExpiry = DateTime.tryParse(expiryString);
        }

        _deviceId ??= results[3];

        _debugLog('AuthService initialized (Secure Storage)');
      } catch (e, stack) {
        LoggerService.e('AuthService initialization failed', e, stack);
      }
    }();

    _initFuture = future;
    return future.whenComplete(() {
      if (identical(_initFuture, future)) {
        _initFuture = null;
      }
    });
  }

  /// 로그아웃 (토큰 삭제)
  static Future<void> logout() async {
    await _clearTokens();
    _debugLog('User logged out');
  }

  /// 테스트 환경에서 가짜 토큰을 설정하기 위한 헬퍼 메서드
  @visibleForTesting
  static void setMockToken({
    String? accessToken,
    String? refreshToken,
    DateTime? expiry,
  }) {
    _authGeneration++;
    _cachedAccessToken = accessToken;
    _cachedRefreshToken = refreshToken;
    _tokenExpiry = expiry;
    _inFlightTokenRequest = null;
    _initFuture = null;
  }
}

/// 인증 관련 예외 클래스
class AuthException implements Exception {
  final String message;
  final bool isNetworkError;
  AuthException(this.message, {this.isNetworkError = false});

  @override
  String toString() => 'AuthException: $message';
}
