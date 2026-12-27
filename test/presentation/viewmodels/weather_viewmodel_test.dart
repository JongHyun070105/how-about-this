import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/data/models/location_models.dart';
import 'package:review_ai/presentation/viewmodels/weather_viewmodel.dart';
import 'package:review_ai/presentation/providers/location_providers.dart';
import 'package:review_ai/services/location_service.dart';
import 'package:review_ai/services/weather_service.dart';

class FakeLocationService implements LocationService {
  UserLocation? mockLocation;
  bool shouldThrow = false;

  @override
  Future<UserLocation?> getCurrentLocation() async {
    if (shouldThrow) throw const UserPermissionDeniedException('Denied');
    return mockLocation;
  }

  @override
  Future<LocationPermissionStatus> checkLocationPermission() async =>
      LocationPermissionStatus.always;

  @override
  Future<LocationPermissionStatus> requestLocationPermission() async =>
      LocationPermissionStatus.always;

  @override
  Future<LocationServiceStatus> checkLocationService() async =>
      LocationServiceStatus.enabled;

  @override
  Future<void> openLocationSettings() async {}

  @override
  Future<void> openAppSettings() async {}

  @override
  void clearLocationCache() {}

  @override
  double calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) => 0.0;

  @override
  bool isValidLocation(double latitude, double longitude) => true;
}

class FakeWeatherService implements WeatherService {
  WeatherCondition mockCondition = WeatherCondition.clear;
  bool shouldThrow = false;
  int clearCacheCount = 0;
  Future<WeatherCondition> Function(double lat, double lng)? onGetWeather;

  @override
  Future<WeatherCondition> getCurrentWeather(double lat, double lng) async {
    if (onGetWeather != null) {
      return onGetWeather!(lat, lng);
    }
    if (shouldThrow) throw Exception('Weather API failed');
    return mockCondition;
  }

  @override
  void clearCache() {
    clearCacheCount++;
  }

  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeLocationService fakeLocationService;
  late FakeWeatherService fakeWeatherService;

  setUp(() {
    fakeLocationService = FakeLocationService();
    fakeWeatherService = FakeWeatherService();
  });

  ProviderContainer createContainer() {
    final container = ProviderContainer(
      overrides: [
        weatherServiceProvider.overrideWith((ref) => fakeWeatherService),
        locationServiceProvider.overrideWithValue(fakeLocationService),
      ],
    );
    return container;
  }

  test('build succeeds and returns WeatherInfo', () async {
    fakeLocationService.mockLocation = UserLocation(
      latitude: 37.5,
      longitude: 127.0,
      timestamp: DateTime.now(),
      accuracy: 1.0,
    );
    fakeWeatherService.mockCondition = WeatherCondition.clouds;

    final container = createContainer();

    // build is async, wait for it
    await container.read(weatherViewModelProvider.future);

    final state = container.read(weatherViewModelProvider);
    expect(state, isA<AsyncData>());
    final data = state.value!;
    expect(data.condition, WeatherCondition.clouds);
    expect(data.message, '구름 낀 날 ☁️ 기분 전환할 맛있는 음식!');
  });

  test('build handles location permission denied', () async {
    fakeLocationService.shouldThrow = true;

    final container = createContainer();
    await container.read(weatherViewModelProvider.future);

    final state = container.read(weatherViewModelProvider);
    expect(state, isA<AsyncData>());
    final data = state.value!;
    expect(data.condition, WeatherCondition.unknown);
    expect(data.message, '위치 권한이 필요해요.');
    expect(data.errorMessage, 'Denied');
  });

  test('build handles weather API error', () async {
    fakeLocationService.mockLocation = UserLocation(
      latitude: 37.5,
      longitude: 127.0,
      timestamp: DateTime.now(),
      accuracy: 1.0,
    );
    fakeWeatherService.shouldThrow = true;

    final container = createContainer();
    await container.read(weatherViewModelProvider.future);

    final state = container.read(weatherViewModelProvider);
    expect(state, isA<AsyncData>());
    final data = state.value!;
    expect(data.condition, WeatherCondition.unknown);
    expect(data.message, '날씨 정보를 불러오지 못했어요.');
    expect(data.errorMessage, isNotNull);
    expect(data.errorMessage, isNot(contains('Exception:')));
  });

  test('build handles null location (e.g. timeout fallback)', () async {
    fakeLocationService.mockLocation = null;

    final container = createContainer();

    await container.read(weatherViewModelProvider.future);

    final state = container.read(weatherViewModelProvider);
    expect(state, isA<AsyncData>());
    expect(state.value, isNull);
  });

  test(
    'refreshWeather clears cache and ignores stale out-of-order responses',
    () async {
      fakeLocationService.mockLocation = UserLocation(
        latitude: 37.5,
        longitude: 127.0,
        timestamp: DateTime.now(),
        accuracy: 1.0,
      );

      final container = createContainer();
      addTearDown(container.dispose);
      await container.read(weatherViewModelProvider.future);

      final firstRefresh = Completer<WeatherCondition>();
      final secondRefresh = Completer<WeatherCondition>();
      var callCount = 0;
      fakeWeatherService.onGetWeather = (_, _) {
        callCount++;
        return callCount == 1 ? firstRefresh.future : secondRefresh.future;
      };

      final notifier = container.read(weatherViewModelProvider.notifier);
      final refresh1 = notifier.refreshWeather();
      final refresh2 = notifier.refreshWeather();

      expect(fakeWeatherService.clearCacheCount, 2);

      // 두 번째 요청이 먼저 완료된 뒤 첫 번째(구) 요청이 뒤늦게 완료되어도 최신 상태를 유지해야 함
      secondRefresh.complete(WeatherCondition.rain);
      await refresh2;
      expect(
        container.read(weatherViewModelProvider).value?.condition,
        WeatherCondition.rain,
      );

      firstRefresh.complete(WeatherCondition.snow);
      await refresh1;
      expect(
        container.read(weatherViewModelProvider).value?.condition,
        WeatherCondition.rain,
      );
    },
  );
}
