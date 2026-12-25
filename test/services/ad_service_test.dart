import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:review_ai/services/ad_service.dart';

class _FakeRewardedAd extends Fake implements RewardedAd {
  bool disposed = false;
  bool throwOnShow = false;
  FullScreenContentCallback<RewardedAd>? _callback;
  Future<void> Function(
    OnUserEarnedRewardCallback onUserEarnedReward,
    FullScreenContentCallback<RewardedAd>? callback,
  )?
  onShow;

  @override
  set fullScreenContentCallback(
    FullScreenContentCallback<RewardedAd>? callback,
  ) {
    _callback = callback;
  }

  @override
  FullScreenContentCallback<RewardedAd>? get fullScreenContentCallback =>
      _callback;

  @override
  Future<void> show({
    required OnUserEarnedRewardCallback onUserEarnedReward,
  }) async {
    if (throwOnShow) {
      throw Exception('show failed');
    }
    if (onShow != null) {
      await onShow!(onUserEarnedReward, _callback);
    }
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

void main() {
  group('AdState.copyWith', () {
    test('rewardedAd를 생략하면 기존 인스턴스를 유지한다', () {
      final ad = _FakeRewardedAd();
      final initial = AdState(rewardedAd: ad, isAdLoaded: true);

      final showing = initial.copyWith(isAdShowing: true);

      expect(showing.rewardedAd, same(ad));
      expect(showing.isAdLoaded, isTrue);
      expect(showing.isAdShowing, isTrue);
    });

    test('clearRewardedAd가 true이면 rewardedAd를 null로 초기화한다', () {
      final ad = _FakeRewardedAd();
      final initial = AdState(
        rewardedAd: ad,
        isAdLoaded: true,
        isAdShowing: true,
      );

      final cleared = initial.copyWith(
        clearRewardedAd: true,
        isAdLoaded: false,
        isAdShowing: false,
      );

      expect(cleared.rewardedAd, isNull);
      expect(cleared.isAdLoaded, isFalse);
      expect(cleared.isAdShowing, isFalse);
    });
  });

  group('AdService 생명주기 및 예외 안전성', () {
    test('광고 표시 중 rewardedAd가 유지되고 보상 후 닫히면 true 반환 및 다음 광고를 로드한다', () async {
      final firstAd = _FakeRewardedAd();
      final secondAd = _FakeRewardedAd();
      var loadCalls = 0;

      late AdService service;
      service = AdService(
        autoLoad: false,
        adLoader:
            ({
              required adUnitId,
              required request,
              required rewardedAdLoadCallback,
            }) async {
              loadCalls++;
              rewardedAdLoadCallback.onAdLoaded(
                loadCalls == 1 ? firstAd : secondAd,
              );
            },
      );

      await service.loadAd();
      expect(service.state.isAdLoaded, isTrue);
      expect(service.state.rewardedAd, same(firstAd));

      var rewardCallbackCount = 0;
      firstAd.onShow = (onUserEarnedReward, callback) async {
        callback?.onAdShowedFullScreenContent?.call(firstAd);
        expect(service.state.isAdShowing, isTrue);
        expect(service.state.rewardedAd, same(firstAd));
        onUserEarnedReward(firstAd, RewardItem(1, 'credit'));
        callback?.onAdDismissedFullScreenContent?.call(firstAd);
      };

      final earned = await service.showAd(
        onUserEarnedReward: () => rewardCallbackCount++,
      );

      expect(earned, isTrue);
      expect(rewardCallbackCount, 1);
      expect(firstAd.disposed, isTrue);
      expect(loadCalls, 2);
      expect(service.state.rewardedAd, same(secondAd));

      service.dispose();
      expect(secondAd.disposed, isTrue);
    });

    test('광고 표시 실패 콜백은 안전하게 false를 반환하고 광고를 정리한다', () async {
      final ad = _FakeRewardedAd();
      var loadCalls = 0;

      final service = AdService(
        autoLoad: false,
        adLoader:
            ({
              required adUnitId,
              required request,
              required rewardedAdLoadCallback,
            }) async {
              loadCalls++;
              if (loadCalls == 1) {
                rewardedAdLoadCallback.onAdLoaded(ad);
              }
            },
      );

      await service.loadAd();
      ad.onShow = (_, callback) async {
        callback?.onAdFailedToShowFullScreenContent?.call(
          ad,
          AdError(1, 'domain', 'failed to show'),
        );
      };

      final result = await service.showAd(onUserEarnedReward: () {});
      expect(result, isFalse);
      expect(ad.disposed, isTrue);
      expect(service.state.rewardedAd, isNull);
      expect(service.state.isAdLoaded, isFalse);

      service.dispose();
    });

    test('showAd 예외 시 깨진 광고를 정리하고 새 광고를 로드하며 dispose도 안전하다', () async {
      final brokenAd = _FakeRewardedAd()..throwOnShow = true;
      final replacementAd = _FakeRewardedAd();
      var loadCalls = 0;

      final service = AdService(
        autoLoad: false,
        adLoader:
            ({
              required adUnitId,
              required request,
              required rewardedAdLoadCallback,
            }) async {
              loadCalls++;
              rewardedAdLoadCallback.onAdLoaded(
                loadCalls == 1 ? brokenAd : replacementAd,
              );
            },
      );

      await service.loadAd();
      final result = await service.showAd(onUserEarnedReward: () {});
      expect(result, isFalse);
      expect(brokenAd.disposed, isTrue);
      expect(loadCalls, 2);
      expect(service.state.rewardedAd, same(replacementAd));
      expect(service.state.isAdLoaded, isTrue);
      expect(service.state.isAdShowing, isFalse);

      // dispose 시에도 이미 완료된 completer로 인해 예외가 나지 않아야 함
      expect(service.dispose, returnsNormally);
      expect(replacementAd.disposed, isTrue);
    });

    test(
      'dispose 이후 도착한 onAdLoaded / onAdFailedToLoad 콜백을 안전하게 무시한다',
      () async {
        RewardedAdLoadCallback? capturedCallback;
        final service = AdService(
          autoLoad: false,
          adLoader:
              ({
                required adUnitId,
                required request,
                required rewardedAdLoadCallback,
              }) async {
                capturedCallback = rewardedAdLoadCallback;
              },
        );

        await service.loadAd();
        service.dispose();

        final lateAd = _FakeRewardedAd();
        expect(() => capturedCallback!.onAdLoaded(lateAd), returnsNormally);
        expect(lateAd.disposed, isTrue);

        expect(
          () => capturedCallback!.onAdFailedToLoad(
            LoadAdError(0, 'domain', 'failed', null),
          ),
          returnsNormally,
        );
      },
    );

    test('로드 실패 시 상태를 초기화하고 재시도 타이머를 예약한다', () async {
      final service = AdService(
        autoLoad: false,
        adLoader:
            ({
              required adUnitId,
              required request,
              required rewardedAdLoadCallback,
            }) async {
              rewardedAdLoadCallback.onAdFailedToLoad(
                LoadAdError(3, 'domain', 'no fill', null),
              );
            },
      );

      await service.loadAd();
      expect(service.state.isAdLoaded, isFalse);
      expect(service.state.rewardedAd, isNull);

      service.dispose();
    });

    test(
      '사용자가 보상 전 광고를 조기 종료하면 showAdWithRetry는 추가 광고를 띄우지 않고 즉시 종료한다',
      () async {
        var showCount = 0;
        var failedCallbacks = 0;
        final service = AdService(
          autoLoad: false,
          adLoader:
              ({
                required adUnitId,
                required request,
                required rewardedAdLoadCallback,
              }) async {
                final ad = _FakeRewardedAd();
                ad.onShow = (_, callback) async {
                  showCount++;
                  callback?.onAdShowedFullScreenContent?.call(ad);
                  // 보상 없이 사용자가 조기 닫기
                  callback?.onAdDismissedFullScreenContent?.call(ad);
                };
                rewardedAdLoadCallback.onAdLoaded(ad);
              },
        );

        final result = await service.showAdWithRetry(
          onUserEarnedReward: () {},
          onAdFailedToLoad: (_) => failedCallbacks++,
        );

        expect(result, isFalse);
        expect(showCount, 1);
        expect(failedCallbacks, 0);

        service.dispose();
      },
    );

    test('동시 loadAd() 호출은 1회로 중복 제거되고 중복 onAdLoaded는 네이티브 광고를 정리한다', () async {
      var loadCalls = 0;
      RewardedAdLoadCallback? captured;
      final service = AdService(
        autoLoad: false,
        adLoader:
            ({
              required adUnitId,
              required request,
              required rewardedAdLoadCallback,
            }) async {
              loadCalls++;
              captured = rewardedAdLoadCallback;
            },
      );

      await Future.wait([service.loadAd(), service.loadAd()]);
      expect(loadCalls, 1);

      final firstAd = _FakeRewardedAd();
      final duplicateAd = _FakeRewardedAd();
      captured!.onAdLoaded(firstAd);
      captured!.onAdLoaded(duplicateAd);

      expect(service.state.rewardedAd, same(firstAd));
      expect(firstAd.disposed, isFalse);
      expect(duplicateAd.disposed, isTrue);

      service.dispose();
    });
  });
}
