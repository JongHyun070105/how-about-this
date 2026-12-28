import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/data/models/location_models.dart';
import 'package:review_ai/presentation/providers/location_providers.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/services/kakao_api_service.dart';
import 'package:review_ai/services/location_service.dart';

class _FakeLocationService extends LocationService {
  final UserLocation? location;
  final Object? getLocationError;
  final LocationPermissionStatus permissionStatus;

  _FakeLocationService(
    this.location, {
    this.getLocationError,
    this.permissionStatus = LocationPermissionStatus.whileInUse,
  });

  @override
  Future<UserLocation?> getCurrentLocation() async {
    if (getLocationError != null) {
      throw getLocationError!;
    }
    return location;
  }

  @override
  Future<LocationPermissionStatus> requestLocationPermission() async =>
      permissionStatus;
}

class _ControllableKakaoApiService extends KakaoApiService {
  final List<Completer<List<KakaoPlace>>> completers;
  int callIndex = 0;

  _ControllableKakaoApiService(this.completers);

  @override
  Future<List<KakaoPlace>> searchRestaurants({
    required String foodName,
    required double latitude,
    required double longitude,
    String? category,
    int radius = 1000,
    int page = 1,
    int size = 15,
  }) {
    return completers[callIndex++].future;
  }

  @override
  List<KakaoPlace> filterRestaurants(
    List<KakaoPlace> restaurants, {
    String? targetCategory,
    String? foodName,
    int? maxDistance,
    double? minRating,
    List<String>? excludeCategories,
  }) => restaurants;
}

KakaoPlace _place(String id, String name) => KakaoPlace(
  id: id,
  placeName: name,
  categoryName: '음식점 > 한식',
  categoryGroupCode: 'FD6',
  categoryGroupName: '음식점',
  phone: '',
  addressName: '서울시 강남구',
  roadAddressName: '서울시 강남구 테헤란로 1',
  x: '127.0',
  y: '37.5',
  placeUrl: 'https://place.map.kakao.com/$id',
  distance: '100',
);

void main() {
  group('Nullable state clearing via copyWith', () {
    test('RestaurantSearchState clears errorMessage and currentLocation', () {
      final location = UserLocation(
        latitude: 37.5,
        longitude: 127.0,
        timestamp: DateTime(2026, 12, 19),
      );
      final initial = RestaurantSearchState(
        status: RestaurantSearchStatus.error,
        errorMessage: '이전 오류',
        currentLocation: location,
      );

      final cleared = initial.copyWith(
        status: RestaurantSearchStatus.idle,
        clearErrorMessage: true,
        clearCurrentLocation: true,
      );

      expect(cleared.errorMessage, isNull);
      expect(cleared.currentLocation, isNull);
    });

    test('ReviewNotifier.setImage(null) clears existing image', () {
      final notifier = ReviewNotifier();
      addTearDown(notifier.dispose);

      notifier.setImage(File('sample.jpg'));
      expect(notifier.state.image, isNotNull);

      notifier.setImage(null);
      expect(notifier.state.image, isNull);
    });
  });

  group('RestaurantSearchNotifier out-of-order response guard', () {
    test(
      'slower older search does not overwrite newer search results',
      () async {
        final firstCompleter = Completer<List<KakaoPlace>>();
        final secondCompleter = Completer<List<KakaoPlace>>();
        final location = UserLocation(
          latitude: 37.5,
          longitude: 127.0,
          timestamp: DateTime(2026, 12, 19),
        );
        final notifier = RestaurantSearchNotifier(
          _FakeLocationService(location),
          _ControllableKakaoApiService([firstCompleter, secondCompleter]),
        );
        addTearDown(notifier.dispose);

        final firstSearch = notifier.searchRestaurants(
          foodName: '치킨',
          category: '한식',
        );
        await Future<void>.delayed(Duration.zero);
        final secondSearch = notifier.searchRestaurants(
          foodName: '초밥',
          category: '일식',
        );

        secondCompleter.complete([_place('2', '최신 초밥집')]);
        await secondSearch;
        expect(notifier.state.restaurants.map((p) => p.placeName), ['최신 초밥집']);

        firstCompleter.complete([_place('1', '오래된 치킨집')]);
        await firstSearch;

        // 오래된 응답이 뒤늦게 도착해도 최신 검색 결과를 덮어쓰지 않아야 함
        expect(notifier.state.restaurants.map((p) => p.placeName), ['최신 초밥집']);

        notifier.clearLocationCache();
        expect(notifier.state.currentLocation, isNull);
        expect(notifier.state.errorMessage, isNull);
      },
    );

    test(
      'LocationException transitions searchRestaurants and requestLocationPermission to noLocation',
      () async {
        final notifier = RestaurantSearchNotifier(
          _FakeLocationService(
            null,
            getLocationError: const LocationException('위치 서비스가 꺼져 있습니다.'),
          ),
          _ControllableKakaoApiService(const []),
        );
        addTearDown(notifier.dispose);

        await notifier.searchRestaurants(foodName: '김치찌개', category: '한식');
        expect(notifier.state.status, RestaurantSearchStatus.noLocation);
        expect(notifier.state.errorMessage, '위치 서비스가 꺼져 있습니다.');

        await notifier.requestLocationPermission();
        expect(notifier.state.status, RestaurantSearchStatus.noLocation);
        expect(notifier.state.errorMessage, '위치 서비스가 꺼져 있습니다.');
      },
    );

    test(
      'unableToDetermine permission is treated as noPermission instead of granted',
      () async {
        final notifier = RestaurantSearchNotifier(
          _FakeLocationService(
            null,
            permissionStatus: LocationPermissionStatus.unableToDetermine,
          ),
          _ControllableKakaoApiService(const []),
        );
        addTearDown(notifier.dispose);

        await notifier.requestLocationPermission();
        expect(notifier.state.status, RestaurantSearchStatus.noPermission);
      },
    );
  });
}
