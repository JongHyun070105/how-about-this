import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:review_ai/config/security_config.dart';

/// 앱 크래시 및 비정상 로그를 수집하고 관리하는 서비스
class CrashReportingService {
  static final CrashReportingService _instance =
      CrashReportingService._internal();

  factory CrashReportingService() => _instance;

  CrashReportingService._internal();

  bool _isInitialized = false;

  FirebaseCrashlytics? _customCrashlytics;
  FirebaseCrashlytics get _crashlytics =>
      _customCrashlytics ?? FirebaseCrashlytics.instance;

  bool get _canAccessCrashlytics =>
      _customCrashlytics != null ||
      (_isInitialized && Firebase.apps.isNotEmpty);

  @visibleForTesting
  set mockCrashlytics(FirebaseCrashlytics? mock) => _customCrashlytics = mock;

  @visibleForTesting
  void resetForTesting() {
    _customCrashlytics = null;
    _isInitialized = false;
  }

  /// Crashlytics 초기화 및 설정
  Future<void> initialize() async {
    if (_isInitialized) return;
    if (_customCrashlytics == null && Firebase.apps.isEmpty) return;

    // Crashlytics 데이터 수집 활성화 (디버그 모드에서는 수집 안 함, 하지만 자체적으로 끄고 켤 수 있음)
    // 원한다면 테스트 목적으로 디버그에서도 킬 수 있지만 기본은 릴리즈에서만 활성화하는 것이 좋습니다.
    await _crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);

    // 기본 커스텀 키 설정
    await _crashlytics.setCustomKey('platform', defaultTargetPlatform.name);
    await _crashlytics.setCustomKey('is_debug', kDebugMode);

    _isInitialized = true;
  }

  /// 강제 크래시 유발 (테스트 용도)
  void throwFatalCrash() {
    if (!_canAccessCrashlytics) return;
    _crashlytics.crash();
  }

  /// 커스텀 로그 기록 (크래시가 발생할 때 함께 수집됨)
  Future<void> log(String message) async {
    if (!_canAccessCrashlytics) return;
    await _crashlytics.log(SecurityConfig.sanitizeErrorMessage(message));
  }

  /// 잡힌 에러(Caught Error)를 Crashlytics로 전송 (민감정보 자동 마스킹)
  Future<void> recordError(
    dynamic exception,
    StackTrace? stack, {
    dynamic reason,
    Iterable<Object> information = const [],
    bool printDetails = kDebugMode,
    bool fatal = false,
  }) async {
    if (!_canAccessCrashlytics) return;
    final rawException = exception?.toString();
    final sanitizedExceptionStr = rawException != null
        ? SecurityConfig.sanitizeErrorMessage(rawException)
        : null;
    final dynamic safeException =
        (rawException != null && sanitizedExceptionStr != rawException)
        ? sanitizedExceptionStr
        : exception;
    final dynamic safeReason = reason != null
        ? SecurityConfig.sanitizeErrorMessage(reason.toString())
        : null;
    final safeInformation = information
        .map<Object>(
          (item) => SecurityConfig.sanitizeErrorMessage(item.toString()),
        )
        .toList();

    await _crashlytics.recordError(
      safeException,
      stack,
      reason: safeReason,
      information: safeInformation,
      printDetails: printDetails,
      fatal: fatal,
    );
  }

  /// 사용자 식별자 설정
  Future<void> setUserIdentifier(String identifier) async {
    if (!_canAccessCrashlytics) return;
    await _crashlytics.setUserIdentifier(identifier);
  }

  /// 커스텀 키 설정
  Future<void> setCustomKey(String key, Object value) async {
    if (!_canAccessCrashlytics) return;
    await _crashlytics.setCustomKey(key, value);
  }
}
