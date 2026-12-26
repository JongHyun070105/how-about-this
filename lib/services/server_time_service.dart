import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:review_ai/config/api_config.dart';
import 'package:review_ai/services/auth_service.dart';
import 'package:review_ai/core/utils/logger_service.dart';

/// 서버 시간 서비스 (시스템 시간 조작 방지)
class ServerTimeService {
  static DateTime? _cachedServerTime;
  static DateTime? _cachedLocalTime;
  static Stopwatch? _cacheAge;
  static Stopwatch? _failureBackoff;
  static Future<({DateTime time, bool isFallback})>? _inFlightRequest;
  static int? _timeOffset; // 서버 시간 - 로컬 시간 (밀리초)
  static int _cacheGeneration = 0;

  static http.Client? _customClient;
  static DateTime Function()? _mockNow;

  static DateTime _now() => _mockNow?.call() ?? DateTime.now();

  @visibleForTesting
  static void setClientForTesting(http.Client? client) {
    _customClient = client;
  }

  @visibleForTesting
  static void setClockForTesting(DateTime Function()? clock) {
    _mockNow = clock;
  }

  @visibleForTesting
  static Duration cacheExpiry = const Duration(minutes: 5);

  @visibleForTesting
  static Duration failureCacheExpiry = const Duration(seconds: 30);

  /// 서버 시간을 가져옵니다 (성공 응답은 5분, 실패 응답은 30초간 캐싱).
  static Future<DateTime> getServerTime() async {
    return (await _getServerTimeResult()).time;
  }

  static Future<({DateTime time, bool isFallback})>
  _getServerTimeResult() async {
    try {
      // 캐시 확인 (절전 모드 중 Stopwatch 정지로 인한 장기 스테일 방지를 위해 벽시계 경과도 함께 확인)
      if (_cachedServerTime != null && _cacheAge != null) {
        final cacheAge = _cacheAge!.elapsed;
        final wallDelta = _cachedLocalTime != null
            ? _now().difference(_cachedLocalTime!)
            : Duration.zero;
        if (cacheAge < cacheExpiry && wallDelta < cacheExpiry) {
          // 캐시된 시간 + 경과 시간
          final serverTime = _cachedServerTime!.add(cacheAge);
          LoggerService.d('Using cached server time: $serverTime');
          return (time: serverTime, isFallback: false);
        }
      }

      final failureBackoff = _failureBackoff;
      if (failureBackoff != null &&
          failureBackoff.elapsed < failureCacheExpiry) {
        return (time: _now(), isFallback: true);
      }
      _failureBackoff = null;

      final inFlightRequest = _inFlightRequest;
      if (inFlightRequest != null) {
        return inFlightRequest;
      }

      final generation = _cacheGeneration;
      final request = _fetchServerTime(generation);
      _inFlightRequest = request;
      try {
        return await request;
      } finally {
        if (identical(_inFlightRequest, request)) {
          _inFlightRequest = null;
        }
      }
    } catch (e) {
      _failureBackoff = Stopwatch()..start();
      LoggerService.e('ServerTimeService error: $e');

      // 에러 발생 시 로컬 시간 사용 (폴백)
      LoggerService.d('Falling back to local time');
      return (time: _now(), isFallback: true);
    }
  }

  static Future<({DateTime time, bool isFallback})> _fetchServerTime(
    int generation,
  ) async {
    try {
      // 서버에서 시간 가져오기
      LoggerService.d('Fetching server time from API');

      final client = _customClient ?? http.Client();
      http.Response? response;
      try {
        for (var attempt = 0; attempt < 2; attempt++) {
          final token = await AuthService.getValidAccessToken();
          response = await client
              .get(
                Uri.parse('${ApiConfig.proxyUrl}/api/server-time'),
                headers: {'Authorization': 'Bearer $token'},
              )
              .timeout(const Duration(seconds: 10));
          if (response.statusCode == 401 && attempt == 0) {
            await AuthService.invalidateAccessToken(failedToken: token);
            continue;
          }
          break;
        }
      } finally {
        if (_customClient == null) {
          client.close();
        }
      }

      if (response != null && response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is! Map<String, dynamic>) {
          throw const FormatException('Invalid server time payload');
        }
        final serverTimeStr = data['serverTime'];
        final serverTimestamp = data['timestamp'];
        if (serverTimeStr is! String || serverTimestamp is! num) {
          throw const FormatException('Missing or invalid server time fields');
        }

        final serverTime = DateTime.parse(serverTimeStr);
        final localTime = _now();

        // clearCache() 이후에 완료된 이전 요청은 캐시와 오프셋을 덮어쓰지 않음
        if (generation == _cacheGeneration) {
          // 시간 오프셋 계산 (서버 - 로컬)
          _timeOffset =
              serverTimestamp.toInt() - localTime.millisecondsSinceEpoch;

          // 캐시 저장
          _cachedServerTime = serverTime;
          _cachedLocalTime = localTime;
          _cacheAge = Stopwatch()..start();
          _failureBackoff = null;
        }

        LoggerService.d('Server time fetched: $serverTime');
        LoggerService.d('Time offset: ${_timeOffset}ms');

        return (time: serverTime, isFallback: false);
      } else {
        throw Exception(
          'Failed to fetch server time: ${response?.statusCode ?? "unknown"}',
        );
      }
    } catch (e) {
      if (generation == _cacheGeneration) {
        _failureBackoff = Stopwatch()..start();
      }
      LoggerService.e('ServerTimeService error: $e');
      LoggerService.d('Falling back to local time');
      return (time: _now(), isFallback: true);
    }
  }

  /// 현재 날짜와 폴백 여부를 함께 가져옵니다 (서버 시간 기준).
  static Future<({DateTime date, bool isFallback})>
  getCurrentDateResult() async {
    final result = await _getServerTimeResult();
    // 서버는 UTC를 반환하고 일일 사용량 제한은 한국 날짜를 기준으로 한다.
    // 실패 시 로컬 시간으로 폴백하더라도 이를 UTC로 바꾼 뒤 같은 KST 날짜
    // 계산을 적용해 서버 성공/실패 경로의 기준을 일치시킨다.
    final koreaTime = result.time.toUtc().add(const Duration(hours: 9));
    return (
      date: DateTime.utc(koreaTime.year, koreaTime.month, koreaTime.day),
      isFallback: result.isFallback,
    );
  }

  /// 현재 날짜 가져오기 (서버 시간 기준)
  static Future<DateTime> getCurrentDate() async {
    return (await getCurrentDateResult()).date;
  }

  /// 시스템 시간 조작 감지
  static Future<bool> detectTimeManipulation() async {
    try {
      if (_timeOffset == null) {
        // 첫 호출이면 조작 없음
        await getServerTime();
        return false;
      }

      final previousOffset = _timeOffset;
      final serverResult = await _getServerTimeResult();
      if (serverResult.isFallback) {
        return false;
      }
      final serverTime = serverResult.time;
      final localTime = _now();
      final currentOffset =
          serverTime.millisecondsSinceEpoch - localTime.millisecondsSinceEpoch;

      // 오프셋 변화가 5분 이상이면 시간 조작 의심
      final offsetDiff = (currentOffset - previousOffset!).abs();
      if (offsetDiff > const Duration(minutes: 5).inMilliseconds) {
        LoggerService.d(
          'Time manipulation detected! Offset changed by ${offsetDiff}ms',
        );
        return true;
      }

      return false;
    } catch (e) {
      LoggerService.e('Error detecting time manipulation: $e');
      return false;
    }
  }

  /// 캐시 초기화
  static void clearCache() {
    _cacheGeneration++;
    _cachedServerTime = null;
    _cachedLocalTime = null;
    _cacheAge = null;
    _failureBackoff = null;
    _inFlightRequest = null;
    _timeOffset = null;
    LoggerService.d('ServerTimeService cache cleared');
  }

  /// 초기화 (앱 시작 시 호출)
  static Future<void> initialize() async {
    try {
      LoggerService.d('ServerTimeService initializing...');
      await getServerTime();
      LoggerService.i('ServerTimeService initialized');
    } catch (e) {
      LoggerService.e('ServerTimeService initialization failed: $e');
    }
  }
}
