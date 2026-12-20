import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/data/models/location_models.dart';
import 'package:review_ai/presentation/providers/location_providers.dart';
import 'package:review_ai/presentation/viewmodels/weather_viewmodel.dart';
import 'package:review_ai/presentation/widgets/common/animated_loading_indicator.dart';
import 'package:review_ai/presentation/widgets/common/app_dialogs.dart';
import 'package:review_ai/services/location_service.dart';
import 'package:review_ai/services/weather_service.dart';

class _ControllableLocationService extends LocationService {
  Completer<UserLocation?>? completer;

  @override
  Future<UserLocation?> getCurrentLocation() {
    if (completer != null) return completer!.future;
    return Future.value(
      UserLocation(
        latitude: 37.5665,
        longitude: 126.9780,
        timestamp: DateTime(2026, 12, 20),
      ),
    );
  }
}

class _StubWeatherService extends WeatherService {
  WeatherCondition nextCondition;

  _StubWeatherService(this.nextCondition);

  @override
  Future<WeatherCondition> getCurrentWeather(double lat, double lng) async {
    return nextCondition;
  }
}

void main() {
  testWidgets('AnimatedLoadingIndicator는 하단 버튼으로의 포인터 이벤트를 차단한다', (
    tester,
  ) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => tapped = true,
                  child: const Text('하단 버튼'),
                ),
              ),
            ),
            const AnimatedLoadingIndicator(messages: ['로딩 중...']),
          ],
        ),
      ),
    );

    await tester.tap(find.text('하단 버튼'), warnIfMissed: false);
    await tester.pump();

    expect(tapped, isFalse);
  });

  testWidgets('showAppDialog는 onConfirm이 있어도 명시적 cancelButtonText를 표시한다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showAppDialog(
                context,
                title: '광고 시청 필요',
                message: '광고를 시청해주세요.',
                confirmButtonText: '다시 시도',
                onConfirm: () {},
                cancelButtonText: '취소',
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    expect(find.text('취소'), findsOneWidget);
    expect(find.text('나중에'), findsNothing);
    expect(find.text('다시 시도'), findsOneWidget);
  });

  test('WeatherViewModel.refreshWeather는 dispose 이후 완료되어도 안전하게 무시한다', () async {
    final locationService = _ControllableLocationService();
    final weatherService = _StubWeatherService(WeatherCondition.clear);

    final container = ProviderContainer(
      overrides: [
        locationServiceProvider.overrideWithValue(locationService),
        weatherServiceProvider.overrideWithValue(weatherService),
      ],
    );

    final sub = container.listen(weatherViewModelProvider, (_, _) {});
    final initial = await container.read(weatherViewModelProvider.future);
    expect(initial?.condition, WeatherCondition.clear);

    // 정상 refreshWeather 동작 확인 (build() 외부 ref.watch 없이 성공)
    weatherService.nextCondition = WeatherCondition.rain;
    await container.read(weatherViewModelProvider.notifier).refreshWeather();
    expect(
      container.read(weatherViewModelProvider).value?.condition,
      WeatherCondition.rain,
    );

    // refreshWeather 진행 중 container dispose 시 크래시 없이 무시
    final pending = Completer<UserLocation?>();
    locationService.completer = pending;
    final refreshFuture = container
        .read(weatherViewModelProvider.notifier)
        .refreshWeather();
    await Future<void>.delayed(Duration.zero);

    sub.close();
    container.dispose();
    pending.complete(
      UserLocation(
        latitude: 37.5,
        longitude: 127.0,
        timestamp: DateTime(2026, 12, 20),
      ),
    );

    await expectLater(refreshFuture, completes);
  });
}
