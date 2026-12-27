import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:review_ai/presentation/providers/location_providers.dart';
import 'package:review_ai/services/location_service.dart';
import 'package:review_ai/services/weather_service.dart';
import 'package:review_ai/data/models/location_models.dart';
import 'package:review_ai/utils/error_handler.dart';

part 'weather_viewmodel.g.dart';

class WeatherInfo {
  final WeatherCondition condition;
  final String message;
  final String? errorMessage;

  WeatherInfo({
    required this.condition,
    required this.message,
    this.errorMessage,
  });
}

@riverpod
WeatherService weatherService(Ref ref) {
  final service = WeatherService();
  ref.onDispose(service.dispose);
  return service;
}

@riverpod
class WeatherViewModel extends _$WeatherViewModel {
  bool _disposed = false;
  int _requestGeneration = 0;

  @override
  FutureOr<WeatherInfo?> build() async {
    _disposed = false;
    final generation = ++_requestGeneration;
    ref.onDispose(() => _disposed = true);
    final weatherService = ref.watch(weatherServiceProvider);
    final locationService = ref.watch(locationServiceProvider);
    final result = await _fetchWeather(weatherService, locationService);
    if (generation != _requestGeneration && state.hasValue) {
      return state.value;
    }
    return result;
  }

  Future<WeatherInfo?> _fetchWeather(
    WeatherService weatherService,
    LocationService locationService,
  ) async {
    try {
      final position = await locationService.getCurrentLocation();
      if (position == null) {
        return null;
      }

      final weather = await weatherService.getCurrentWeather(
        position.latitude,
        position.longitude,
      );

      final message = _getWeatherMessage(weather);
      return WeatherInfo(condition: weather, message: message);
    } on UserPermissionDeniedException catch (e) {
      return WeatherInfo(
        condition: WeatherCondition.unknown,
        message: '위치 권한이 필요해요.',
        errorMessage: e.message,
      );
    } catch (e) {
      return WeatherInfo(
        condition: WeatherCondition.unknown,
        message: '날씨 정보를 불러오지 못했어요.',
        errorMessage: ErrorHandler.sanitizeMessage(e),
      );
    }
  }

  Future<void> refreshWeather() async {
    if (_disposed) return;
    final generation = ++_requestGeneration;
    final weatherService = ref.read(weatherServiceProvider);
    final locationService = ref.read(locationServiceProvider);
    weatherService.clearCache();
    state = const AsyncValue.loading();
    final nextState = await AsyncValue.guard(
      () => _fetchWeather(weatherService, locationService),
    );
    if (_disposed || generation != _requestGeneration) return;
    state = nextState;
  }

  String _getWeatherMessage(WeatherCondition weather) {
    switch (weather) {
      case WeatherCondition.rain:
      case WeatherCondition.drizzle:
      case WeatherCondition.thunderstorm:
        return '비가 오네요 ☔ 뜨끈한 국물이나 파전 어때요?';
      case WeatherCondition.snow:
        return '눈이 내려요 ❄️ 따뜻한 전골 요리 추천해요!';
      case WeatherCondition.clear:
        return '날씨가 참 좋네요 ☀️ 시원한 냉면이나 아이스 커피?';
      case WeatherCondition.clouds:
        return '구름 낀 날 ☁️ 기분 전환할 맛있는 음식!';
      default:
        return '';
    }
  }
}
