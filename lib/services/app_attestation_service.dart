import 'dart:async';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:review_ai/core/utils/logger_service.dart';

/// Firebase App Check를 통해 앱/기기 무결성 증명을 관리합니다.
class AppAttestationService {
  AppAttestationService._();

  @visibleForTesting
  static Duration tokenTimeout = const Duration(seconds: 5);

  static const Duration _initTimeout = Duration(seconds: 8);

  static bool _initialized = false;
  static Future<void>? _initFuture;

  static Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    final pending = _initFuture;
    if (pending != null) return pending;

    final future = () async {
      await FirebaseAppCheck.instance
          .activate(
            providerAndroid: kReleaseMode
                ? const AndroidPlayIntegrityProvider()
                : const AndroidDebugProvider(),
            providerApple: kReleaseMode
                ? const AppleAppAttestWithDeviceCheckFallbackProvider()
                : const AppleDebugProvider(),
          )
          .timeout(_initTimeout);
      await FirebaseAppCheck.instance
          .setTokenAutoRefreshEnabled(true)
          .timeout(_initTimeout);
      _initialized = true;
    }();

    _initFuture = future;
    return future.whenComplete(() {
      if (identical(_initFuture, future)) {
        _initFuture = null;
      }
    });
  }

  static Future<String?> getToken() async {
    final pending = _initFuture;
    if (!_initialized && pending != null) {
      try {
        await pending.timeout(_initTimeout);
      } catch (error, stack) {
        LoggerService.e('App attestation initialization failed', error, stack);
        return null;
      }
    }
    if (!_initialized) return null;
    try {
      return await FirebaseAppCheck.instance.getToken().timeout(tokenTimeout);
    } catch (error, stack) {
      LoggerService.e('App attestation token unavailable', error, stack);
      return null;
    }
  }

  static Future<bool> verifyIntegrity() async {
    if (kDebugMode) return true;
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }
}
