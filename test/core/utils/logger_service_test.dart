import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/core/utils/logger_service.dart';
import 'package:review_ai/services/crash_reporting_service.dart';

class _FakeCrashlytics implements FirebaseCrashlytics {
  final List<({dynamic exception, dynamic reason, bool fatal})> recordedErrors =
      [];

  @override
  Future<void> recordError(
    dynamic exception,
    StackTrace? stack, {
    dynamic reason,
    Iterable<Object> information = const [],
    bool? printDetails,
    bool fatal = false,
  }) async {
    recordedErrors.add((exception: exception, reason: reason, fatal: fatal));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeCrashlytics fakeCrashlytics;

  setUp(() {
    fakeCrashlytics = _FakeCrashlytics();
    CrashReportingService().mockCrashlytics = fakeCrashlytics;
  });

  tearDown(() {
    LoggerService.debugModeOverride = null;
  });

  group('LoggerService 보안 마스킹 및 릴리즈 모드 동작 검증', () {
    test('sanitize는 null을 빈 문자열로, 민감정보를 마스킹된 문자열로 반환한다', () {
      expect(LoggerService.sanitize(null), '');
      const secret = 'AIzaSyBfNotry0ovUtyRgFhbkTGAu2KH8-RV4lU';
      final cleaned = LoggerService.sanitize('Failed with $secret');
      expect(cleaned, isNot(contains(secret)));
      expect(cleaned, contains('API_KEY_HIDDEN'));
    });

    test('릴리즈 모드에서는 d/i/w를 콘솔·Crashlytics로 출력하지 않고 e/f만 마스킹해 전송한다', () {
      LoggerService.debugModeOverride = false;

      LoggerService.d('debug secret');
      LoggerService.i('info secret');
      LoggerService.w('warn secret');
      expect(fakeCrashlytics.recordedErrors, isEmpty);

      const jwt =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';
      LoggerService.e('Auth failed: Bearer $jwt', Exception('Bearer $jwt'));
      LoggerService.f('Fatal path /var/mobile/Containers/Data/app.json');

      expect(fakeCrashlytics.recordedErrors, hasLength(2));

      final nonFatal = fakeCrashlytics.recordedErrors[0];
      expect(nonFatal.fatal, isFalse);
      expect(nonFatal.reason.toString(), isNot(contains(jwt)));
      expect(nonFatal.exception.toString(), isNot(contains(jwt)));
      expect(nonFatal.reason.toString(), contains('TOKEN_HIDDEN'));

      final fatal = fakeCrashlytics.recordedErrors[1];
      expect(fatal.fatal, isTrue);
      expect(fatal.reason.toString(), isNot(contains('app.json')));
      expect(fatal.reason.toString(), contains('PATH_HIDDEN/'));
    });

    test('디버그 모드에서는 Crashlytics로 전송하지 않는다', () {
      LoggerService.debugModeOverride = true;

      LoggerService.d('debug d');
      LoggerService.i('debug i');
      LoggerService.w('debug w');
      LoggerService.e('debug error');
      LoggerService.f('debug fatal');

      expect(fakeCrashlytics.recordedErrors, isEmpty);
    });
  });
}
