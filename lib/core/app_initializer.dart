import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:review_ai/services/crash_reporting_service.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:review_ai/core/utils/logger_service.dart';

import '../firebase_options.dart';
import 'package:review_ai/config/security_config.dart';
import 'package:review_ai/services/auth_service.dart';
import 'package:review_ai/services/app_attestation_service.dart';
import 'package:review_ai/services/config_service.dart';
import 'package:review_ai/services/remote_config_service.dart';
import 'package:review_ai/services/server_time_service.dart';
import 'package:review_ai/services/notification_service.dart';

class AppInitializer {
  static Future<void> initializePreRun() async {
    WidgetsFlutterBinding.ensureInitialized();
    await _configureSystemUI();
  }

  static Future<void> initializePostRun() async {
    // 가장 먼저 서버 설정 및 Firebase 키 로드 (Firebase 초기화에 필수)
    await ConfigService.getAdMobConfig(); // 캐시/서버로부터 설정 미리 가져오기
    await DefaultFirebaseOptions.loadServerKeys();

    // Firebase 초기화 (재시도 시 duplicate-app 크래시 방지)
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    // Crash Reporting 시스템 초기화 (App Check 등 후속 초기화 오류도 누락 없이 수집)
    await CrashReportingService().initialize().catchError((error, stack) {
      LoggerService.e(
        'CrashReportingService initialization failed',
        error,
        stack,
      );
    });

    configureGlobalErrorHandlers();

    // 정식 빌드는 Play Integrity/App Attest, 디버그 빌드는 Firebase Debug
    // provider를 사용합니다. 서버 강제 전환 전에는 실패를 기록하고 진행합니다.
    await AppAttestationService.initialize().catchError((error, stack) {
      LoggerService.e('App attestation initialization failed', error, stack);
    });

    // Firebase Performance
    await FirebasePerformance.instance
        .setPerformanceCollectionEnabled(true)
        .catchError((error, stack) {
          LoggerService.e(
            'FirebasePerformance initialization failed',
            error,
            stack,
          );
        });

    // 인증 토큰을 먼저 로드하여 ServerTimeService 등 인증 의존 서비스와의 콜드 스타트 레이스 방지
    await AuthService.initialize().catchError((e) {
      LoggerService.e('AuthService initialization failed: $e');
    });

    // 필수 서비스 초기화 (Splash 장기 블로킹 방지를 위해 5초 타임아웃 적용)
    await runBoundedStartupTasks([
      (name: 'SecurityInitializer', task: SecurityInitializer.initialize),
      (name: 'MobileAds', task: () => MobileAds.instance.initialize()),
      (
        name: 'RemoteConfigService',
        task: () => RemoteConfigService().initialize(),
      ),
      (name: 'ServerTimeService', task: ServerTimeService.initialize),
      (
        name: 'NotificationService',
        task: () => NotificationService().initialize(),
      ),
    ]);

    SecurityConfig.logAdConfiguration();
  }

  /// 전역 Flutter/비동기 에러 핸들러 등록 (테스트 가능)
  @visibleForTesting
  static void configureGlobalErrorHandlers({
    CrashReportingService? crashReporting,
  }) {
    final reporter = crashReporting ?? CrashReportingService();

    // Flutter 프레임워크 에러 (레이아웃/이미지 등 비치명적 UI 에러는 non-fatal로 기록)
    FlutterError.onError = (errorDetails) {
      if (kDebugMode) {
        FlutterError.presentError(errorDetails);
      }
      unawaited(
        reporter
            .recordError(
              errorDetails.exception,
              errorDetails.stack,
              reason: errorDetails.context,
              printDetails: kDebugMode,
              fatal: false,
            )
            .catchError((_) {}),
      );
    };

    // 잡히지 않은 비동기 에러
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(
        reporter
            .recordError(error, stack, printDetails: kDebugMode, fatal: true)
            .catchError((_) {}),
      );
      return true;
    };
  }

  /// 콜드 스타트 서비스들을 개별 타임아웃/에러 격리 하에 병렬 초기화
  @visibleForTesting
  static Future<void> runBoundedStartupTasks(
    List<({String name, Future<Object?> Function() task})> tasks, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    await Future.wait(
      tasks.map((entry) async {
        try {
          await entry.task().timeout(timeout);
        } catch (e) {
          LoggerService.e('${entry.name} initialization failed: $e');
        }
      }),
    );
  }

  static Future<void> _configureSystemUI() async {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
    );
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
}
