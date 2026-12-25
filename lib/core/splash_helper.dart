import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:review_ai/core/utils/logger_service.dart';
import 'package:review_ai/utils/network_utils.dart';
import 'package:url_launcher/url_launcher.dart';

/// 스플래시 화면 초기화 시 사용되는 유틸리티성 헬퍼 메소드 제공
class SplashHelper {
  @visibleForTesting
  static Future<bool> Function()? mockCheckInternetConnectivity;

  /// 인터넷 연결 활성화 여부 확인
  static Future<bool> checkInternetConnectivity() {
    final mock = mockCheckInternetConnectivity;
    if (mock != null) return mock();
    return NetworkUtils.checkInternetConnectivity();
  }

  /// 앱 업데이트용 스토어 URL 열기
  ///
  /// iOS 9+ / Android 11+에서 `canLaunchUrl`은 `https` 스킴 질의가 제한될 수 있으므로
  /// 외부 앱으로 직접 실행하고 실패 시 플랫폼 기본 모드로 폴백합니다.
  static Future<bool> launchStoreUrl({
    Future<bool> Function(Uri uri, {LaunchMode mode})? launcher,
  }) async {
    final url = Platform.isIOS
        ? 'https://itunes.apple.com/app/id6751484486'
        : 'https://play.google.com/store/apps/details?id=com.jonghyun.reviewai_flutter';
    final uri = Uri.parse(url);
    final launchFn = launcher ?? launchUrl;
    try {
      final launched = await launchFn(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return true;
      return await launchFn(uri, mode: LaunchMode.platformDefault);
    } catch (e, stack) {
      LoggerService.e('Failed to launch store URL', e, stack);
      return false;
    }
  }
}
