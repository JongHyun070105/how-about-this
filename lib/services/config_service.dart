import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:review_ai/config/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:review_ai/core/utils/logger_service.dart';

/// 동적 설정 서비스 (AdMob ID, Clarity ID, Firebase 키 등)
class ConfigService {
  @visibleForTesting
  static http.Client? mockClient;

  @visibleForTesting
  static SharedPreferences? mockPrefs;

  @visibleForTesting
  static int? mockTimeMs;

  static final http.Client _defaultClient = http.Client();

  static http.Client get _client => mockClient ?? _defaultClient;
  static int _nowMs() => mockTimeMs ?? DateTime.now().millisecondsSinceEpoch;

  static const String _cacheKey = 'remote_config_cache';
  static const String _cacheTimeKey = 'remote_config_cache_time';
  static const Duration _cacheExpiry = Duration(hours: 24);
  static const Duration _failureBackoffDuration = Duration(seconds: 30);

  static Map<String, dynamic>? _cachedConfig;
  static int? _cachedConfigTimeMs;
  static Map<String, dynamic>? _fallbackCachedConfig;
  static int? _failureBackoffUntilMs;
  static SharedPreferences? _prefs;
  static Future<Map<String, dynamic>>? _inFlightRequest;
  static int _cacheGeneration = 0;

  // 기본 Clarity ID (서버에서 가져오기 전 폴백)
  static const String _defaultClarityId = 'sy9cat27ff';

  /// SharedPreferences 인스턴스 캐시
  static Future<SharedPreferences> _getPrefs() async {
    if (mockPrefs != null) return mockPrefs!;
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  /// AdMob 설정 가져오기
  static Future<Map<String, dynamic>> getAdMobConfig() {
    // 캐시된 설정 확인
    final cachedConfig = _cachedConfig;
    final cachedConfigTime = _cachedConfigTimeMs;
    if (cachedConfig != null && cachedConfigTime != null) {
      final cacheAge = _nowMs() - cachedConfigTime;
      if (cacheAge >= 0 &&
          cacheAge < _cacheExpiry.inMilliseconds &&
          _hasValidFirebaseConfig(cachedConfig)) {
        LoggerService.d('Using cached AdMob config');
        return Future.value(cachedConfig);
      }
      _cachedConfig = null;
      _cachedConfigTimeMs = null;
    }

    // 실패 직후 단기 백오프 캐시 확인 (초기 부팅 중 3회 연속 /api/config 타임아웃 방지)
    final fallbackConfig = _fallbackCachedConfig;
    final backoffUntil = _failureBackoffUntilMs;
    if (fallbackConfig != null && backoffUntil != null) {
      final remaining = backoffUntil - _nowMs();
      if (remaining > 0 &&
          remaining <= _failureBackoffDuration.inMilliseconds) {
        LoggerService.d('Using fallback AdMob config during failure backoff');
        return Future.value(fallbackConfig);
      }
      _fallbackCachedConfig = null;
      _failureBackoffUntilMs = null;
    }

    final existing = _inFlightRequest;
    if (existing != null) {
      return existing;
    }

    final generation = _cacheGeneration;
    final request = _loadAdMobConfig(generation);
    _inFlightRequest = request;
    return request.whenComplete(() {
      if (identical(_inFlightRequest, request)) {
        _inFlightRequest = null;
      }
    });
  }

  static Future<Map<String, dynamic>> _loadAdMobConfig(int generation) async {
    try {
      // 로컬 캐시 확인
      final prefs = await _getPrefs();
      final cachedData = prefs.getString(_cacheKey);
      final cachedTime = prefs.getInt(_cacheTimeKey);

      if (cachedData != null && cachedTime != null) {
        final cacheAge = _nowMs() - cachedTime;
        if (cacheAge >= 0 && cacheAge < _cacheExpiry.inMilliseconds) {
          final decodedCache = _decodeConfigMap(cachedData);
          // firebase 키가 없거나 비어 있으면 구버전/손상 캐시이므로 무시하고 다시 가져옴
          if (decodedCache != null && _hasValidFirebaseConfig(decodedCache)) {
            if (generation == _cacheGeneration) {
              _cachedConfig = decodedCache;
              _cachedConfigTimeMs = cachedTime;
            }
            LoggerService.i('Loaded AdMob config from local cache');
            return decodedCache;
          } else {
            LoggerService.w(
              'Cache ignored: invalid or missing firebase config',
            );
          }
        }
      }

      // 서버에서 새 설정 가져오기
      LoggerService.d('Fetching AdMob config from server');
      final response = await _client
          .get(Uri.parse('${ApiConfig.proxyUrl}/api/config'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final responseBody = utf8.decode(response.bodyBytes);
        final config = _decodeConfigMap(responseBody);
        if (config != null && _hasValidFirebaseConfig(config)) {
          // 캐시 저장 (clearCache 이후 도착한 이전 응답은 캐시하지 않음)
          if (generation == _cacheGeneration) {
            final fetchedAt = _nowMs();
            await prefs.setString(_cacheKey, responseBody);
            await prefs.setInt(_cacheTimeKey, fetchedAt);

            if (generation == _cacheGeneration) {
              _cachedConfig = config;
              _cachedConfigTimeMs = fetchedAt;
              _fallbackCachedConfig = null;
              _failureBackoffUntilMs = null;
            }
          }
          LoggerService.d('AdMob config fetched and cached');
          return config;
        }
        LoggerService.w(
          'ConfigService fallback: invalid JSON or missing Firebase keys',
        );
        return _recordFallback(_fallbackConfig(prefs), generation);
      }

      // 서버가 설정 엔드포인트를 거부하거나 아직 제공하지 않는 경우는
      // 앱 기본값/만료 캐시로 복구 가능한 fallback 경로이므로 error로 분류하지 않는다.
      LoggerService.w(
        'ConfigService fallback: server returned ${response.statusCode}',
      );
      return _recordFallback(_fallbackConfig(prefs), generation);
    } catch (e, stack) {
      LoggerService.e('ConfigService error: $e', e, stack);

      // 네트워크/파싱 예외 발생 시 로컬 캐시 사용 (만료되었어도)
      try {
        final prefs = await _getPrefs();
        return _recordFallback(_fallbackConfig(prefs), generation);
      } catch (cacheError, cacheStack) {
        LoggerService.e(
          'ConfigService fallback cache load error: $cacheError',
          cacheError,
          cacheStack,
        );
      }

      return _recordFallback(_defaultConfig(), generation);
    }
  }

  static Map<String, dynamic> _recordFallback(
    Map<String, dynamic> fallback,
    int generation,
  ) {
    if (generation == _cacheGeneration) {
      _fallbackCachedConfig = fallback;
      _failureBackoffUntilMs =
          _nowMs() + _failureBackoffDuration.inMilliseconds;
    }
    return fallback;
  }

  static bool _hasValidFirebaseConfig(Map<String, dynamic> config) {
    final firebase = config['firebase'];
    if (firebase is! Map<String, dynamic>) return false;
    final androidKey = firebase['apiKeyAndroid'];
    final iosKey = firebase['apiKeyIos'];
    return androidKey is String &&
        androidKey.trim().isNotEmpty &&
        iosKey is String &&
        iosKey.trim().isNotEmpty;
  }

  static Map<String, dynamic>? _decodeConfigMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _fallbackConfig(SharedPreferences prefs) {
    final cachedData = prefs.getString(_cacheKey);
    if (cachedData != null) {
      final decoded = _decodeConfigMap(cachedData);
      if (decoded != null) {
        LoggerService.i('Using expired config cache as fallback');
        return decoded;
      }
      LoggerService.w('Ignoring corrupted config cache during fallback');
    }

    LoggerService.i('Using default config fallback');
    return _defaultConfig();
  }

  static Map<String, dynamic> _defaultConfig() {
    return {
      'adMob': {
        'ios': {'rewarded': '', 'banner': ''},
        'android': {'rewarded': '', 'banner': ''},
      },
    };
  }

  /// AdMob Ad Unit ID 가져오기
  static Future<String> getAdUnitId({
    required String platform, // 'ios' 또는 'android'
    required String adType, // 'rewarded' 또는 'banner'
  }) async {
    try {
      final config = await getAdMobConfig();
      final adMobConfig = config['adMob'] as Map<String, dynamic>?;

      if (adMobConfig == null) {
        LoggerService.d('AdMob config not found');
        return '';
      }

      final platformKey = platform.toLowerCase();
      final platformConfig = adMobConfig[platformKey] as Map<String, dynamic>?;
      if (platformConfig == null) {
        LoggerService.d('Platform config not found for $platform');
        return '';
      }

      final adUnitId = platformConfig[adType] as String? ?? '';
      LoggerService.i(
        'AdMob $platform $adType ID: ${adUnitId.isEmpty ? "empty" : "loaded"}',
      );

      return adUnitId;
    } catch (e, stack) {
      LoggerService.e('Error getting AdMob ID: $e', e, stack);
      return '';
    }
  }

  /// Clarity 프로젝트 ID 가져오기
  static Future<String> getClarityProjectId() async {
    try {
      final config = await getAdMobConfig();
      return (config['clarityProjectId'] as String?) ?? _defaultClarityId;
    } catch (e, stack) {
      LoggerService.e('Error getting Clarity ID: $e', e, stack);
      return _defaultClarityId;
    }
  }

  /// Firebase API Key 가져오기 (플랫폼별)
  static Future<String?> getFirebaseApiKey({required String platform}) async {
    try {
      final config = await getAdMobConfig();
      final firebaseConfig = config['firebase'] as Map<String, dynamic>?;
      if (firebaseConfig == null) return null;
      final key = platform.toLowerCase() == 'android'
          ? 'apiKeyAndroid'
          : 'apiKeyIos';
      return firebaseConfig[key] as String?;
    } catch (e, stack) {
      LoggerService.e('Error getting Firebase API key: $e', e, stack);
      return null;
    }
  }

  /// 캐시 클리어
  static Future<void> clearCache() async {
    _cacheGeneration++;
    _cachedConfig = null;
    _cachedConfigTimeMs = null;
    _fallbackCachedConfig = null;
    _failureBackoffUntilMs = null;
    _inFlightRequest = null;
    try {
      final prefs = await _getPrefs();
      await prefs.remove(_cacheKey);
      await prefs.remove(_cacheTimeKey);
      LoggerService.d('ConfigService cache cleared');
    } catch (e, stack) {
      LoggerService.e('Error clearing config cache: $e', e, stack);
    }
  }

  /// 테스트 환경에서 인메모리 캐시 및 Preferences 객체를 리셋하기 위한 헬퍼
  @visibleForTesting
  static void resetInMemoryCache() {
    _cacheGeneration++;
    _cachedConfig = null;
    _cachedConfigTimeMs = null;
    _fallbackCachedConfig = null;
    _failureBackoffUntilMs = null;
    _inFlightRequest = null;
    _prefs = null;
  }
}
