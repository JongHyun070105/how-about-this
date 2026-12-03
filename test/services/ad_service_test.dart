import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:review_ai/services/ad_service.dart';

class _FakeRewardedAd extends Fake implements RewardedAd {}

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
}
