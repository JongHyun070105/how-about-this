import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:review_ai/config/api_config.dart';
import 'package:review_ai/core/utils/logger_service.dart';
import 'package:review_ai/services/auth_service.dart';

enum WeatherCondition {
  clear,
  clouds,
  rain,
  snow,
  thunderstorm,
  drizzle,
  atmosphere, // Mist, Smoke, Haze, etc.
  unknown,
}

class WeatherService {
  final http.Client _client;
  final bool _ownsClient;

  @visibleForTesting
  double Function(double, double, double, double)? mockDistanceBetween;

  @visibleForTesting
  DateTime? mockCurrentTime;

  DateTime get _now => mockCurrentTime ?? DateTime.now();

  // 캐시 필드
  WeatherCondition? _cachedCondition;
  DateTime? _cachedAt;
  double? _cachedLat;
  double? _cachedLng;
  int _cacheGeneration = 0;
  Future<WeatherCondition>? _inFlightRequest;
  double? _inFlightLat;
  double? _inFlightLng;

  // 캐시 정책 상수
  static const Duration _cacheDuration = Duration(minutes: 15);
  static const double _distanceThresholdMeters = 500.0;

  WeatherService({http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  /// 현재 날씨를 가져옵니다 (로컬 캐싱 적용).
  Future<WeatherCondition> getCurrentWeather(double lat, double lng) async {
    if (!lat.isFinite ||
        !lng.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180) {
      LoggerService.w('WeatherService: Invalid coordinates provided');
      return WeatherCondition.unknown;
    }

    // 1. 캐시가 존재하고 유효한지 확인 (15분 이내 & 500m 이내 동일 위치)
    if (_isCacheValid(lat, lng)) {
      LoggerService.d(
        'WeatherService: Using cached weather condition: $_cachedCondition',
      );
      return _cachedCondition!;
    }

    // 2. 동일 좌표로 이미 진행 중인 요청이 있으면 중복 호출 대신 공유
    final existing = _inFlightRequest;
    if (existing != null && _inFlightLat == lat && _inFlightLng == lng) {
      return existing;
    }

    final generation = ++_cacheGeneration;
    final request = _fetchCurrentWeather(lat, lng, generation);
    _inFlightRequest = request;
    _inFlightLat = lat;
    _inFlightLng = lng;
    try {
      return await request;
    } finally {
      if (identical(_inFlightRequest, request)) {
        _inFlightRequest = null;
        _inFlightLat = null;
        _inFlightLng = null;
      }
    }
  }

  Future<WeatherCondition> _fetchCurrentWeather(
    double lat,
    double lng,
    int generation,
  ) async {
    try {
      // Cloudflare Worker 프록시를 통해 날씨 정보 조회 (ApiConfig.proxyUrl 활용)
      final url = Uri.parse('${ApiConfig.proxyUrl}/weather?lat=$lat&lon=$lng');

      http.Response? response;
      for (var attempt = 0; attempt < 2; attempt++) {
        String? token;
        try {
          token = await AuthService.getValidAccessToken();
        } catch (e) {
          LoggerService.w('WeatherService: 토큰 획득 실패: $e');
        }

        final headers = <String, String>{
          'Content-Type': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        };

        response = await _client
            .get(url, headers: headers)
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 401 &&
            token != null &&
            token.isNotEmpty &&
            attempt == 0) {
          await AuthService.invalidateAccessToken(failedToken: token);
          continue;
        }
        break;
      }

      if (response != null && response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        if (data is Map<String, dynamic> && data['weather'] is List) {
          final weatherList = data['weather'] as List;
          if (weatherList.isNotEmpty && weatherList[0] is Map) {
            final mainVal = weatherList[0]['main'];
            if (mainVal != null) {
              final main = mainVal.toString().toLowerCase();
              final condition = _mapWeatherCondition(main);

              // 유효한 날씨 상태만 최신 요청인 경우 캐시 업데이트
              if (condition != WeatherCondition.unknown &&
                  generation == _cacheGeneration) {
                _cachedCondition = condition;
                _cachedAt = _now;
                _cachedLat = lat;
                _cachedLng = lng;
              }

              return condition;
            }
          }
        }
        LoggerService.w('WeatherService: Unexpected weather response format');
      } else {
        LoggerService.e('Weather API Error: ${response?.statusCode}');
      }
    } catch (e, stack) {
      LoggerService.e('Weather Service Error: $e', e, stack);
    }
    return WeatherCondition.unknown;
  }

  /// 캐시 유효성 판단
  bool _isCacheValid(double lat, double lng) {
    if (_cachedCondition == null ||
        _cachedAt == null ||
        _cachedLat == null ||
        _cachedLng == null) {
      return false;
    }

    // 시간 만료 검증 (시계가 뒤로 이동한 경우도 안전하게 만료 처리)
    final timeDiff = _now.difference(_cachedAt!);
    if (timeDiff.isNegative || timeDiff >= _cacheDuration) {
      return false;
    }

    // 위치 오차 검증 (500m 이내)
    try {
      final distance = mockDistanceBetween != null
          ? mockDistanceBetween!(_cachedLat!, _cachedLng!, lat, lng)
          : Geolocator.distanceBetween(_cachedLat!, _cachedLng!, lat, lng);
      return distance <= _distanceThresholdMeters;
    } catch (e) {
      // Geolocator 계산 실패 시 안전하게 캐시 무효화
      return false;
    }
  }

  /// 날씨 캐시 초기화
  void clearCache() {
    _cacheGeneration++;
    _cachedCondition = null;
    _cachedAt = null;
    _cachedLat = null;
    _cachedLng = null;
    _inFlightRequest = null;
    _inFlightLat = null;
    _inFlightLng = null;
  }

  /// 클라이언트 자원 해제 (직접 생성한 클라이언트만 종료)
  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  WeatherCondition _mapWeatherCondition(String main) {
    switch (main) {
      case 'clear':
        return WeatherCondition.clear;
      case 'clouds':
        return WeatherCondition.clouds;
      case 'rain':
        return WeatherCondition.rain;
      case 'snow':
        return WeatherCondition.snow;
      case 'thunderstorm':
        return WeatherCondition.thunderstorm;
      case 'drizzle':
        return WeatherCondition.drizzle;
      case 'mist':
      case 'smoke':
      case 'haze':
      case 'dust':
      case 'fog':
      case 'sand':
      case 'ash':
      case 'squall':
      case 'tornado':
        return WeatherCondition.atmosphere;
      default:
        return WeatherCondition.unknown;
    }
  }
}
