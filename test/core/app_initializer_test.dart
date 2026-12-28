import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/core/app_initializer.dart';
import 'package:review_ai/services/crash_reporting_service.dart';

class _RecordingCrashlytics implements FirebaseCrashlytics {
  final List<
    ({dynamic exception, dynamic reason, bool? printDetails, bool fatal})
  >
  records = [];
  bool shouldThrow = false;

  @override
  Future<void> recordError(
    dynamic exception,
    StackTrace? stack, {
    dynamic reason,
    Iterable<Object> information = const [],
    bool? printDetails = true,
    bool fatal = false,
  }) async {
    if (shouldThrow) {
      throw StateError('crashlytics unavailable');
    }
    records.add((
      exception: exception,
      reason: reason,
      printDetails: printDetails,
      fatal: fatal,
    ));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppInitializer', () {
    test(
      'configureGlobalErrorHandlers records FlutterError as non-fatal and PlatformDispatcher error as fatal',
      () async {
        final previousFlutterOnError = FlutterError.onError;
        final previousPlatformOnError = PlatformDispatcher.instance.onError;
        final fakeCrashlytics = _RecordingCrashlytics();
        final crashReporting = CrashReportingService()
          ..mockCrashlytics = fakeCrashlytics;

        addTearDown(() {
          FlutterError.onError = previousFlutterOnError;
          PlatformDispatcher.instance.onError = previousPlatformOnError;
          crashReporting.resetForTesting();
        });

        AppInitializer.configureGlobalErrorHandlers(
          crashReporting: crashReporting,
        );

        final details = FlutterErrorDetails(
          exception: StateError('overflow'),
          stack: StackTrace.current,
          context: ErrorDescription('during layout'),
        );
        FlutterError.onError!(details);
        await Future<void>.delayed(Duration.zero);

        expect(fakeCrashlytics.records, hasLength(1));
        expect(fakeCrashlytics.records.first.fatal, isFalse);
        expect(fakeCrashlytics.records.first.printDetails, kDebugMode);
        expect(
          fakeCrashlytics.records.first.reason.toString(),
          contains('during layout'),
        );

        final handled = PlatformDispatcher.instance.onError!(
          Exception('unhandled async'),
          StackTrace.current,
        );
        await Future<void>.delayed(Duration.zero);

        expect(handled, isTrue);
        expect(fakeCrashlytics.records, hasLength(2));
        expect(fakeCrashlytics.records.last.fatal, isTrue);
        expect(fakeCrashlytics.records.last.printDetails, kDebugMode);

        // Crashlytics 오류 시에도 미처리 예외를 전파하지 않아야 함
        fakeCrashlytics.shouldThrow = true;
        expect(() => FlutterError.onError!(details), returnsNormally);
        expect(
          () => PlatformDispatcher.instance.onError!(
            Exception('another'),
            StackTrace.current,
          ),
          returnsNormally,
        );
        await Future<void>.delayed(Duration.zero);
      },
    );

    test(
      'runBoundedStartupTasks bounds hanging services and isolates failing ones',
      () async {
        var succeeded = false;
        final stopwatch = Stopwatch()..start();

        await AppInitializer.runBoundedStartupTasks([
          (
            name: 'FastService',
            task: () async {
              succeeded = true;
            },
          ),
          (
            name: 'FailingService',
            task: () async {
              throw StateError('init boom');
            },
          ),
          (name: 'HangingService', task: () => Completer<void>().future),
        ], timeout: const Duration(milliseconds: 50));

        stopwatch.stop();
        expect(succeeded, isTrue);
        expect(stopwatch.elapsedMilliseconds, lessThan(500));
      },
    );
  });
}
