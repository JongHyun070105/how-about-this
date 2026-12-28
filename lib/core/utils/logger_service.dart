import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';
import 'package:review_ai/config/security_config.dart';
import 'package:review_ai/services/crash_reporting_service.dart';

/// 앱 전역 로깅 시스템
///
/// - 개발 모드: 콘솔에 시각적으로 구조화된 로그 출력
/// - 프로덕트 모드: 민감정보 마스킹 후 에러 로그를 Firebase Crashlytics로 전송 (콘솔/logcat 출력 차단)
class LoggerService {
  @visibleForTesting
  static bool? debugModeOverride;

  static bool get _isDebugMode => debugModeOverride ?? kDebugMode;

  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 2,
      errorMethodCount: 8,
      lineLength: 120,
      colors: true,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.dateAndTime,
    ),
  );

  /// 민감정보(토큰/API 키/로컬 경로)를 마스킹하여 안전하게 변환
  static String sanitize(dynamic value) {
    if (value == null) return '';
    return SecurityConfig.sanitizeErrorMessage(value.toString());
  }

  /// 디버그 로그 - 개발 중에만 필요한 정보
  static void d(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    if (!_isDebugMode) return;
    _logger.d(message, error: error, stackTrace: stackTrace);
  }

  /// 정보성 로그 - 주요 이벤트 (API 호출 완료 등)
  static void i(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    if (!_isDebugMode) return;
    _logger.i(message, error: error, stackTrace: stackTrace);
  }

  /// 경고 로그 - 예외 상황이지만 앱 실행에는 문제 없는 경우
  static void w(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    if (!_isDebugMode) return;
    _logger.w(message, error: error, stackTrace: stackTrace);
  }

  /// 에러 로그 - 심각한 문제
  /// 프로덕션 환경에서는 민감정보를 마스킹하여 Crashlytics에 자동으로 기록됩니다.
  static void e(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    if (_isDebugMode) {
      _logger.e(message, error: error, stackTrace: stackTrace);
      return;
    }

    final sanitizedMessage = sanitize(message);
    final sanitizedError = error != null ? sanitize(error) : sanitizedMessage;
    unawaited(
      CrashReportingService()
          .recordError(
            sanitizedError,
            stackTrace,
            reason: sanitizedMessage,
            printDetails: false,
            fatal: false,
          )
          .catchError((_) {}),
    );
  }

  /// 치명적 에러 로그
  static void f(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    if (_isDebugMode) {
      _logger.f(message, error: error, stackTrace: stackTrace);
      return;
    }

    final sanitizedMessage = sanitize(message);
    final sanitizedError = error != null ? sanitize(error) : sanitizedMessage;
    unawaited(
      CrashReportingService()
          .recordError(
            sanitizedError,
            stackTrace,
            reason: sanitizedMessage,
            printDetails: false,
            fatal: true,
          )
          .catchError((_) {}),
    );
  }
}
