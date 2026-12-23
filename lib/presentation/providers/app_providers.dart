import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:review_ai/services/usage_tracking_service.dart';
import 'package:review_ai/services/app_review_service.dart';
import 'package:review_ai/services/remote_config_service.dart';

/// Remote Config 서비스 프로바이더
final remoteConfigServiceProvider = Provider((ref) => RemoteConfigService());

/// 사용량 추적 서비스 프로바이더
final usageTrackingServiceProvider = Provider((ref) {
  final remoteConfigService = ref.watch(remoteConfigServiceProvider);
  return UsageTrackingService(remoteConfigService);
});

/// 인앱 리뷰 서비스 프로바이더
final appReviewServiceProvider = Provider((ref) {
  final remoteConfigService = ref.watch(remoteConfigServiceProvider);
  return AppReviewService(remoteConfigService);
});
